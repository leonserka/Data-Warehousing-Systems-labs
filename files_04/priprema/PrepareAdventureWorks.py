"""Prepare the eight AdventureWorks source tables needed by PostgreSQL Lab 4.

Uses Python's standard library and psql. No SQL Server backup is restored.
Data is pinned to Microsoft's original AdventureWorks release, before the 2025
date-shifted sample refresh. Existing source rows are preserved on subsequent runs.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import getpass
import hashlib
import io
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import urllib.request


ROOT = Path(__file__).resolve().parent
COMMIT = 'ab944915aed4d08b43f298b3a442d8eff447d9a1'
BASE_URL = (
    'https://raw.githubusercontent.com/microsoft/sql-server-samples/'
    f'{COMMIT}/samples/databases/adventure-works/oltp-install-script/'
)
# Filename, target table, selected original column indices, target columns.
TABLES = [
    ('ProductCategory', 'production.productcategory', [0, 1], ['productcategoryid', 'name']),
    ('ProductSubcategory', 'production.productsubcategory', [0, 1, 2],
     ['productsubcategoryid', 'productcategoryid', 'name']),
    ('Product', 'production.product', [0, 1, 2, 5, 18],
     ['productid', 'name', 'productnumber', 'color', 'productsubcategoryid']),
    ('Person', 'person.person', [0, 4, 6, 10],
     ['businessentityid', 'firstname', 'lastname', 'demographics']),
    ('Customer', 'sales.customer', [0, 1, 2], ['customerid', 'personid', 'storeid']),
    ('SalesTerritory', 'sales.salesterritory', [0, 1, 2, 3],
     ['territoryid', 'name', 'countryregioncode', 'territorygroup']),
    ('SalesOrderHeader', 'sales.salesorderheader', [0, 2, 10, 12],
     ['salesorderid', 'orderdate', 'customerid', 'territoryid']),
    ('SalesOrderDetail', 'sales.salesorderdetail', [1, 0, 4, 3, 8],
     ['salesorderdetailid', 'salesorderid', 'productid', 'orderqty', 'linetotal']),
]


def sql_literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def run_psql(options, database, sql=None, script=None, capture=False, sensitive=False):
    command = [options.psql, '-X', '-w', '-h', options.host, '-p', options.port,
               '-U', options.user, '-d', database, '-v', 'ON_ERROR_STOP=1', '-P', 'pager=off']
    if sql is not None:
        command.extend(['-At', '-c', sql])
    if script is not None:
        command.extend(['-f', str(script)])
    try:
        result = subprocess.run(command, capture_output=capture or sensitive,
                                text=True, encoding='utf-8', check=True)
    except subprocess.CalledProcessError:
        if sensitive:
            raise RuntimeError('Credential setup failed. Check PostgreSQL permissions.') from None
        raise
    return result.stdout.strip() if capture else None


def download_and_convert(specification):
    name, table, indices, columns = specification
    cache = ROOT / 'data'
    cache.mkdir(exist_ok=True)
    raw_path = cache / f'{name}.raw'
    if not raw_path.exists():
        with urllib.request.urlopen(BASE_URL + name + '.csv', timeout=60) as response:
            payload = response.read()
        temporary = raw_path.with_suffix('.download')
        temporary.write_bytes(payload)
        temporary.replace(raw_path)
    raw = raw_path.read_bytes()
    encoding = 'utf-16' if raw.startswith((b'\xff\xfe', b'\xfe\xff')) else 'utf-8-sig'
    text = raw.decode(encoding)
    if name == 'Person':
        rows = [row.split('+|') for row in re.split(r'&\|\r?\n', text) if row.strip()]
    else:
        rows = [row.split('\t') for row in text.splitlines() if row.strip()]
    converted = cache / f'{name}.csv'
    with converted.open('w', encoding='utf-8', newline='') as output:
        writer = csv.writer(output, lineterminator='\n')
        writer.writerow(columns)
        for row in rows:
            writer.writerow([row[index].lstrip('\ufeff') for index in indices])
    return {
        'name': name, 'table': table, 'columns': columns, 'rows': len(rows),
        'file': converted, 'sha256': hashlib.sha256(raw).hexdigest(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--psql', default=shutil.which('psql') or
                        'C:/Program Files/PostgreSQL/17/bin/psql.exe')
    parser.add_argument('--host', default=os.environ.get('PGHOST', 'localhost'))
    parser.add_argument('--port', default=os.environ.get('PGPORT', '5432'))
    parser.add_argument('--user', default=os.environ.get('PGUSER', 'postgres'))
    parser.add_argument('--prompt-password', action='store_true',
                        help='Prompt once for the local PostgreSQL password, without saving it.')
    options = parser.parse_args()
    os.environ['PGCLIENTENCODING'] = 'UTF8'
    if options.prompt_password:
        os.environ['PGPASSWORD'] = getpass.getpass('PostgreSQL password: ')

    with ThreadPoolExecutor(max_workers=4) as workers:
        datasets = list(workers.map(download_and_convert, TABLES))

    for database in ['adventureworks2019', 'labdw']:
        exists = run_psql(options, 'postgres',
                          f'SELECT 1 FROM pg_database WHERE datname = {sql_literal(database)}',
                          capture=True)
        if not exists:
            run_psql(options, 'postgres', f'CREATE DATABASE {database}')

    run_psql(options, 'adventureworks2019', script=ROOT / 'AdventureWorksSource.sql')
    counts = [int(run_psql(options, 'adventureworks2019',
                           f"SELECT count(*) FROM {dataset['table']}", capture=True))
              for dataset in datasets]
    if not any(counts):
        commands = ['\\set ON_ERROR_STOP on', 'BEGIN;']
        for dataset in datasets:
            path = sql_literal(dataset['file'].as_posix())
            columns = ', '.join(dataset['columns'])
            commands.append(
                f"\\copy {dataset['table']} ({columns}) FROM {path} WITH (FORMAT csv, HEADER true)"
            )
        commands.append('COMMIT;')
        import_file = ROOT / 'data' / 'import_source.psql'
        import_file.write_text('\n'.join(commands) + '\n', encoding='utf-8')
        run_psql(options, 'adventureworks2019', script=import_file)
    elif counts != [dataset['rows'] for dataset in datasets]:
        raise RuntimeError('Existing source row counts differ. Source data was preserved. '
                           'Inspect adventureworks2019 before importing.')
    else:
        print('Existing AdventureWorks source rows preserved.')

    # A dedicated read-only login connects the warehouse to the source database.
    # Its generated password exists only in memory and PostgreSQL catalogs.
    password = secrets.token_urlsafe(32)
    login = 'lab4_source_reader'
    role_exists = run_psql(options, 'postgres',
                           f'SELECT 1 FROM pg_roles WHERE rolname = {sql_literal(login)}',
                           capture=True)
    role_command = 'ALTER ROLE' if role_exists else 'CREATE ROLE'
    run_psql(options, 'postgres',
             f'{role_command} {login} LOGIN PASSWORD {sql_literal(password)}', sensitive=True)
    run_psql(options, 'adventureworks2019', f'''
        GRANT CONNECT ON DATABASE adventureworks2019 TO {login};
        GRANT USAGE ON SCHEMA production, person, sales TO {login};
        GRANT SELECT ON ALL TABLES IN SCHEMA production, person, sales TO {login};
    ''', capture=True)

    foreign_sql = f'''
        BEGIN;
        CREATE EXTENSION IF NOT EXISTS postgres_fdw;
        CREATE SERVER IF NOT EXISTS adventureworks_source FOREIGN DATA WRAPPER postgres_fdw
            OPTIONS (host {sql_literal(options.host)}, port {sql_literal(options.port)},
                     dbname 'adventureworks2019');
        ALTER SERVER adventureworks_source OPTIONS
            (SET host {sql_literal(options.host)}, SET port {sql_literal(options.port)},
             SET dbname 'adventureworks2019');
        DROP USER MAPPING IF EXISTS FOR CURRENT_USER SERVER adventureworks_source;
        CREATE USER MAPPING FOR CURRENT_USER SERVER adventureworks_source
            OPTIONS (user '{login}', password {sql_literal(password)});
        CREATE SCHEMA IF NOT EXISTS source_production;
        CREATE SCHEMA IF NOT EXISTS source_person;
        CREATE SCHEMA IF NOT EXISTS source_sales;
    '''
    for dataset in datasets:
        schema, table = dataset['table'].split('.')
        target = f'source_{schema}.{table}'
        exists = run_psql(options, 'labdw',
                          f'SELECT to_regclass({sql_literal(target)}) IS NOT NULL', capture=True)
        if exists != 't':
            foreign_sql += (
                f'IMPORT FOREIGN SCHEMA {schema} LIMIT TO ({table}) '
                f'FROM SERVER adventureworks_source INTO source_{schema};\n'
            )
    foreign_sql += 'COMMIT;'
    # Capture output so a server error cannot print a statement containing the password.
    run_psql(options, 'labdw', foreign_sql, sensitive=True)

    manifest = {
        'source_commit': COMMIT, 'source_url': BASE_URL,
        'note': 'Official CSV source, not a restore of the supplied .bak. Lab 4 column subset.',
        'tables': [{key: value for key, value in dataset.items() if key != 'file'}
                   for dataset in datasets],
    }
    (ROOT / 'data' / 'source_manifest.json').write_text(
        json.dumps(manifest, indent=2) + '\n', encoding='utf-8'
    )
    print('Ready: source adventureworks2019, warehouse labdw, eight foreign tables.')
    for dataset in datasets:
        print(f"{dataset['table']}: {dataset['rows']} rows")


if __name__ == '__main__':
    main()
