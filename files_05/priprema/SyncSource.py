"""Copy a consistent source snapshot between the existing PostgreSQL databases.

Uses psql COPY and Python's standard library. No server DLL is required.
With CT enabled, only changed source rows are copied after the first snapshot.
"""

import argparse
import getpass
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


# Source table, key column, columns with matching PostgreSQL types.
TABLES = [
    ('production.productcategory', 'productcategoryid', 'productcategoryid integer PRIMARY KEY, name varchar(50)'),
    ('production.productsubcategory', 'productsubcategoryid',
     'productsubcategoryid integer PRIMARY KEY, productcategoryid integer, name varchar(50)'),
    ('production.product', 'productid',
     'productid integer PRIMARY KEY, name varchar(50), productnumber varchar(25), color varchar(15), productsubcategoryid integer'),
    ('person.person', 'businessentityid',
     'businessentityid integer PRIMARY KEY, firstname varchar(50), lastname varchar(50), demographics xml'),
    ('sales.customer', 'customerid', 'customerid integer PRIMARY KEY, personid integer, storeid integer'),
    ('sales.salesterritory', 'territoryid',
     'territoryid integer PRIMARY KEY, name varchar(50), countryregioncode varchar(3), territorygroup varchar(50)'),
    ('sales.salesorderheader', 'salesorderid',
     'salesorderid integer PRIMARY KEY, orderdate timestamp, customerid integer, territoryid integer, comment text'),
    ('sales.salesorderdetail', 'salesorderdetailid',
     'salesorderdetailid integer PRIMARY KEY, salesorderid integer, productid integer, orderqty smallint, linetotal numeric(28,6)'),
]


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--full', action='store_true', help='Refresh all eight source mirrors.')
    parser.add_argument('--metadata-only', action='store_true', help='Copy CT status after disabling tracking.')
    parser.add_argument('--prompt-password', action='store_true')
    parser.add_argument('--psql', default=os.environ.get('LAB5_PSQL') or shutil.which('psql')
                        or 'C:/Program Files/PostgreSQL/17/bin/psql.exe')
    options = parser.parse_args()
    if options.prompt_password:
        os.environ['PGPASSWORD'] = getpass.getpass('PostgreSQL password: ')
    os.environ['PGCLIENTENCODING'] = 'UTF8'

    def run(database, sql=None, script=None):
        command = [options.psql, '-X', '-w', '-h', os.environ.get('PGHOST', 'localhost'),
                   '-p', os.environ.get('PGPORT', '5432'), '-U', os.environ.get('PGUSER', 'postgres'),
                   '-d', database, '-v', 'ON_ERROR_STOP=1', '-At']
        command += ['-c', sql] if sql is not None else ['-f', str(script)]
        result = subprocess.run(command, capture_output=True, text=True, encoding='utf-8')
        if result.returncode:
            raise RuntimeError(result.stderr.strip())
        return result.stdout.strip()

    source_has_ct = run('adventureworks2019', "SELECT to_regclass('ct.control') IS NOT NULL") == 't'
    local_has_state = run('labdw', "SELECT to_regclass('etl.lab5_sourcesync') IS NOT NULL") == 't'
    cached = {'version': -1, 'generation': -1}
    if local_has_state:
        payload = run('labdw', 'SELECT json_build_object(\'version\', version, \'generation\', generation) '
                              'FROM etl.lab5_sourcesync WHERE id=1')
        if payload:
            cached = json.loads(payload)

    with tempfile.TemporaryDirectory(prefix='lab5-sync-') as folder:
        temporary = Path(folder)
        export = ['\\set ON_ERROR_STOP on', 'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;']
        if source_has_ct:
            # The source export itself decides full vs delta using the same snapshot.
            status_path = temporary / 'status.json'
            export.append("\\copy (SELECT json_build_object('currentversion',currentversion,"
                          "'minvalidversion',minvalidversion,'enabled',enabled,'generation',generation) "
                          "FROM ct.control WHERE id=1) TO "
                          + literal(status_path.as_posix()))
            export.append('SELECT (enabled AND generation = ' + str(cached['generation'])
                          + ' AND minvalidversion <= ' + str(cached['version'])
                          + ' AND currentversion >= ' + str(cached['version'])
                          + (') AS use_delta FROM ct.control WHERE id=1 \\gset' if not options.full
                             else ' AND false) AS use_delta FROM ct.control WHERE id=1 \\gset'))
            # Use explicit columns to keep COPY robust when metadata is extended.
            export.append('\\copy (SELECT id,currentversion,minvalidversion,enabled,generation FROM ct.control) TO '
                          + literal((temporary / 'control.csv').as_posix()) + ' WITH CSV')
            export.append('\\copy ct.changes TO ' + literal((temporary / 'changes.csv').as_posix()) + ' WITH CSV')

        if not options.metadata_only:
            for index, (table, key, declaration) in enumerate(TABLES):
                columns = ','.join(column.strip().split()[0] for column in declaration.split(','))
                # Numeric type's comma is handled separately below.
                if table == 'sales.salesorderdetail':
                    columns = 'salesorderdetailid,salesorderid,productid,orderqty,linetotal'
                tracked = table not in ('production.productcategory', 'production.productsubcategory')
                path = literal((temporary / f'{index}.csv').as_posix())
                if source_has_ct:
                    export.append('\\if :use_delta')
                    condition = (f"EXISTS (SELECT 1 FROM ct.changes WHERE sourcetable={literal(table)} "
                                 f'AND changeversion>{cached["version"]} AND rowid={table}.{key})') if tracked else 'false'
                    export.append(f'\\copy (SELECT {columns} FROM {table} WHERE {condition}) TO {path} WITH CSV')
                    export.append('\\else')
                export.append(f'\\copy (SELECT {columns} FROM {table}) TO {path} WITH CSV')
                if source_has_ct:
                    export.append('\\endif')
        export.append('COMMIT;')
        export_path = temporary / 'export.psql'
        export_path.write_text('\n'.join(export) + '\n', encoding='utf-8')
        run('adventureworks2019', script=export_path)

        status = json.loads((temporary / 'status.json').read_text(encoding='utf-8').strip()) if source_has_ct else None
        delta = bool(status and status['enabled'] and not options.full
                     and status['generation'] == cached['generation']
                     and status['minvalidversion'] <= cached['version'] <= status['currentversion'])
        publish = ['\\set ON_ERROR_STOP on', 'BEGIN;', 'SELECT pg_advisory_xact_lock(505099);',
                   'CREATE SCHEMA IF NOT EXISTS etl;',
                   'CREATE TABLE IF NOT EXISTS etl.lab5_sourcesync '
                   '(id integer PRIMARY KEY CHECK(id=1), version bigint, generation bigint);']
        publish.append(f'''DO $$ BEGIN
            IF EXISTS (SELECT 1 FROM etl.lab5_sourcesync WHERE id=1
                       AND (version <> {cached['version']} OR generation <> {cached['generation']})) THEN
                RAISE EXCEPTION 'Source cache changed concurrently. Run SyncSource.py again.';
            END IF;
        END; $$;''')
        for schema in ['source_production', 'source_person', 'source_sales', 'source_ct']:
            publish.append(f'CREATE SCHEMA IF NOT EXISTS {schema};')
        publish.extend([
            'CREATE TABLE IF NOT EXISTS source_ct.control '
            '(id integer PRIMARY KEY, currentversion bigint, minvalidversion bigint, enabled boolean, generation bigint);',
            'CREATE TABLE IF NOT EXISTS source_ct.changes '
            '(sourcetable varchar(80),rowid integer,parentid integer,changeversion bigint,insertversion bigint,operation char(1),'
            'PRIMARY KEY(sourcetable,rowid,parentid));',
        ])
        if source_has_ct:
            publish.append('TRUNCATE source_ct.control, source_ct.changes;')
            for name in ['control', 'changes']:
                publish.append(f'\\copy source_ct.{name} FROM '
                               + literal((temporary / f'{name}.csv').as_posix()) + ' WITH CSV')

        if not options.metadata_only:
            for index, (table, key, declaration) in enumerate(TABLES):
                schema, name = table.split('.')
                target = f'source_{schema}.{name}'
                # Preserve the old FDW objects for environments where the DLL becomes available.
                publish.append(f'''DO $$ BEGIN
                    IF EXISTS (SELECT 1 FROM pg_class WHERE oid=to_regclass('{target}') AND relkind='f') THEN
                        ALTER FOREIGN TABLE {target} RENAME TO {name}_fdw;
                    END IF;
                END; $$;''')
                publish.append(f'CREATE TABLE IF NOT EXISTS {target} ({declaration});')
                if delta:
                    publish.append(f'DELETE FROM {target} WHERE {key} IN '
                                   f'(SELECT rowid FROM source_ct.changes WHERE sourcetable={literal(table)} '
                                   f'AND changeversion>{cached["version"]});')
                else:
                    publish.append(f'TRUNCATE {target};')
                publish.append(f'\\copy {target} FROM ' + literal((temporary / f'{index}.csv').as_posix()) + ' WITH CSV')
        if not options.metadata_only:
            version = status['currentversion'] if status else -1
            generation = status['generation'] if status else -1
            publish.append(f'INSERT INTO etl.lab5_sourcesync VALUES (1,{version},{generation}) '
                           'ON CONFLICT(id) DO UPDATE SET version=EXCLUDED.version,generation=EXCLUDED.generation;')
        publish.append('COMMIT;')
        publish_path = temporary / 'publish.psql'
        publish_path.write_text('\n'.join(publish) + '\n', encoding='utf-8')
        run('labdw', script=publish_path)
        mode = 'metadata' if options.metadata_only else ('CT delta' if delta else 'full snapshot')
        print(f'Source sync OK ({mode}), version {status["currentversion"] if status else "CT off"}.')


if __name__ == '__main__':
    main()
