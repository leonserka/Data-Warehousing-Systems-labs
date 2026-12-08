# Lab 5a i Lab 5b u PostgreSQL-u

Oba laba nastavljaju na dovršeni Lab 4. Koristimo postojeće baze **adventureworks2019** za izvor i **labdw** za skladište. Izvor se uređuje u adventureworks2019, a staging, dimenzije, činjenica i analize izvršavaju se u labdw. U tablicama zadataka ispod piše koja baza ide uz svaku skriptu.

Broj u nazivu odgovara zadatku. Slovo `a` ili `b` označava lab, a dodatni broj označava podzadatak, primjerice `01_1a` i `01_2a`. Dokument Lab5b više različitih odjeljaka označava brojem 4. Zato datoteke `04_1b` do `04_4b` pokrivaju staging, dimenzije i činjenicu, a `04_6b` do `04_9b` četiri analitička upita. Mape [lab5a](lab5a/) i [lab5b](lab5b/) sadrže PostgreSQL skripte i Word upute za svoj lab. U podmapama `Files/` nalaze se priložene SQL Server skripte.

## PostgreSQL prilagodbe

SQL Server CHANGE_TRACKING i CHANGETABLE ovdje su prilagođeni pomoću PostgreSQL triggera. U izvornoj shemi `ct` čuvaju se samo ključ retka, njegova zadnja operacija I/U/D i verzija. Aktualne vrijednosti čitaju se iz izvornih tablica. Promjene i brojač potvrđuju se zajedno s izvornom transakcijom. Brojač se zaključava do COMMIT-a kako istodobne transakcije ne bi preskočile nečiju još nepotvrđenu verziju.

Praćenje obuhvaća šest tablica iz zadatka. Nema automatskog čišćenja nakon sedam dana. Ponovno uključivanje praćenja započinje novu generaciju i traži novu početnu snimku. Jedan PostgreSQL CALL je atomski i greška poništava njegove promjene.

Izvor iz Laba 4 sadržavao je samo potrebne stupce. [`00_1a_PripremaIzvora.sql`](lab5a/00_1a_PripremaIzvora.sql) dodaje automatske ID-jeve, oznaku testnog računa, cijenu i popust. Trigger održava LineTotal pri unosu i promjeni količine, kao izračunati stupac u SQL Serveru.

### Veza između dviju baza

Windows Application Control u ovom okruženju blokira učitavanje `postgres_fdw.dll`. Prijenos zato obavlja `priprema/SyncSource.py` pomoću standardnog klijenta `psql` i COPY naredbi. Politike Windowsa ostaju pod upravljanjem sustava.

Tablice `source_sales`, `source_person`, `source_production` i `source_ct` u labdw sada su lokalne, konzistentne kopije izvora. Prethodne foreign tablice sačuvane su s nastavkom `_fdw`. SQL procedure koriste iste nazive izvornih tablica kao prije. Početna sinkronizacija kopira osam tablica u jednoj izvornoj snimci i jednoj transakciji skladišta. Kad je CT aktivan, sljedeća sinkronizacija prenosi samo promijenjene retke šest praćenih tablica.

**Nakon svake promjene u adventureworks2019, a prije čitanja promjena ili punjenja skladišta, pokreni sinkronizaciju iz terminala.**

```powershell
python files_05/priprema/SyncSource.py --prompt-password
```

`--full` izričito radi punu snimku. Nakon isključivanja CT-a dovoljan je `--metadata-only` za prijenos statusa. Naredbe se pokreću iz korijena repozitorija. Lozinka se unosi skriveno i ne sprema se u datoteke.

## Ručno pokretanje

U VS Codeu pokreni pojedinačne `.sql` datoteke redom iz tablica ispod. Za svaki korak odaberi navedenu bazu, a na označenim mjestima pokreni `SyncSource.py` iz terminala.

Testni INSERT-i prepoznaju oznake postojećih testnih računa i preskaču već izvršen test. Ponovno pokretanje tako čuva broj testnih računa. Nakon prve demonstracije novi CT prolaz bez dodatnih promjena opravdano vraća 0 novih i 0 promijenjenih stavki.

## Lab 5a po zadacima

| Zadatak | Datoteka | Baza i svrha |
| --- | --- | --- |
| Priprema | [`00_1a_PripremaIzvora.sql`](lab5a/00_1a_PripremaIzvora.sql) | adventureworks2019, dopuna izvornih stupaca i ID-jeva |
| Priprema | Sinkronizacija `--full`, zatim [`00_2a_PripremaSkladista.sql`](lab5a/00_2a_PripremaSkladista.sql) | labdw, priprema spremanja početnih rezultata |
| 1 | [`01_1a_PocetnoStanje.sql`](lab5a/01_1a_PocetnoStanje.sql) | labdw, kontrolna točka i njezina trajna početna kopija |
| 1 | [`01_2a_ProdajaPrije.sql`](lab5a/01_2a_ProdajaPrije.sql) | labdw, prodaja po datumima i spremanje prvog rezultata, uključujući prazan rezultat |
| 2 | [`02_1a_InsertRacuna.sql`](lab5a/02_1a_InsertRacuna.sql) | adventureworks2019, tri nova računa sa stavkama 2, 3 i 4 |
| 2 | Sinkronizacija, zatim [`02_2a_ProvjeraIzvora.sql`](lab5a/02_2a_ProvjeraIzvora.sql) | labdw, provjera izvora nakon inserta |
| 3 | [`03a_LoadStagingINC.sql`](lab5a/03a_LoadStagingINC.sql) | labdw, definira i poziva usp_LoadStagingINC, samo ID-jevi veći od kontrolne točke |
| 4 | [`04a_LoadFactSales.sql`](lab5a/04a_LoadFactSales.sql) | labdw, poziva postojeći usp_LoadFactSalesFull |
| 5 | [`05a_Provjera.sql`](lab5a/05a_Provjera.sql) | labdw, prodaja po datumima i nova kontrolna točka |

U Word dokumentu početak prvog CTE upita nedostaje. U zadatku `01_2a` rekonstruiran je upit za grupiranje po datumu i filtriranje raspona 2026-01-01 do 2026-12-10.

**Zadatak 4 izričito traži full load iz Laba 4, koji briše cijelu činjenicu prije punjenja. Budući da 5a staging sadrži samo nove stavke, nakon tog zadatka činjenica privremeno sadrži samo delta prodaju.** To je izvedeno prema tekstu zadatka. Povijest se ponovno usklađuje početnom snimkom `02_1b` prije CT učitavanja. Kod samostalnog ponavljanja 5a nemoj rezultate činjenice tumačiti kao cijelu povijest do novog punjenja pune početne snimke.

Prvi prolaz 5a daje tri nove stavke, količinu 9 i iznos 197.820000. Za 2026-10-01 očekuje se količina 5 i iznos 109.900000, a za 2026-10-05 količina 4 i iznos 87.920000. Nakon testova 5b stari račun mijenja količinu i datum, pa ti iznosi više nisu očekivani konačni rezultat. Prva kontrolna točka i prvi dnevni rezultat sačuvani su u `etl.lab5a_pocetnostanje` i `etl.lab5a_prodajaprije`.

## Lab 5b po zadacima

| Zadatak | Datoteka | Baza i svrha |
| --- | --- | --- |
| 1 | [`01_1b_CT_UkljuciIzvor.sql`](lab5b/01_1b_CT_UkljuciIzvor.sql) | adventureworks2019, uključi praćenje šest tablica |
| 1 | Sinkronizacija `--full`, zatim [`01_2b_CT_PoveziSkladiste.sql`](lab5b/01_2b_CT_PoveziSkladiste.sql) | labdw, CT stanje i priprema serije |
| 2 | [`02_1b_CT_PocetnoStanje.sql`](lab5b/02_1b_CT_PocetnoStanje.sql) | labdw, puna početna snimka i početna CT verzija |
| 2 | [`02_2b_CT_Promjene.sql`](lab5b/02_2b_CT_Promjene.sql) | labdw, šest pregleda I/U/D i aktualnih vrijednosti |
| 3 | [`03b_InsertUpdate.sql`](lab5b/03b_InsertUpdate.sql) | adventureworks2019, novi kupac, teritorij, proizvod, tri računa i UPDATE-i |
| 3 | Sinkronizacija i ponavljanje [`02_2b_CT_Promjene.sql`](lab5b/02_2b_CT_Promjene.sql) | labdw, pregled promjena nakon testa |
| 4 | [`04_1b_LoadStagingDimenzijeCT.sql`](lab5b/04_1b_LoadStagingDimenzijeCT.sql) | labdw, samo promjene dimenzija i snimka zahvaćenih računa |
| 4 | [`04_2b_ProvjeraDimenzija.sql`](lab5b/04_2b_ProvjeraDimenzija.sql) | labdw, usporedba staginga i dimenzija prije punjenja |
| 4 | [`04_3b_LoadDimenzije.sql`](lab5b/04_3b_LoadDimenzije.sql) | labdw, postojeće SCD1/SCD2 procedure sa zajedničkim datumom promjene |
| 4 | Ponoviti [`04_2b_ProvjeraDimenzija.sql`](lab5b/04_2b_ProvjeraDimenzija.sql) | labdw, stanje nakon punjenja |
| 4 | [`04_4b_LoadFactSalesCT.sql`](lab5b/04_4b_LoadFactSalesCT.sql) | labdw, CT učitavanje činjenice iz isporučene skripte 14 |
| Analitički 1 | [`04_6b_MjesecniPorast.sql`](lab5b/04_6b_MjesecniPorast.sql) | labdw, rast prema prethodnom kalendarskom mjesecu |
| Analitički 2 | [`04_7b_GodisnjiPorastKategorije.sql`](lab5b/04_7b_GodisnjiPorastKategorije.sql) | labdw, godina se zadaje u prvom retku (`params`). Vrijednost 2013 uspoređuje 2013. i 2012. |
| Analitički 3 | [`04_8b_Top10Proizvoda.sql`](lab5b/04_8b_Top10Proizvoda.sql) | labdw, prvih deset proizvoda zbrojenih preko svih SCD2 verzija |
| Analitički 4 | [`04_9b_Demografija.sql`](lab5b/04_9b_Demografija.sql) | labdw, Education iz XML-a, godišnja prodaja i aktivni kupci |
| 5, na kraju | [`05_1b_CT_IskljuciIzvor.sql`](lab5b/05_1b_CT_IskljuciIzvor.sql) | adventureworks2019, isključi šest CT triggera |
| 5, na kraju | Sinkronizacija `--metadata-only`, zatim [`05_2b_CT_IskljuciSkladiste.sql`](lab5b/05_2b_CT_IskljuciSkladiste.sql) | labdw, poništi spremljenu CT verziju |

U primjeru 5b dva nova računa koriste postojeći proizvod 878, a treći novi proizvod. Pri prvom izvođenju prvi datum novih računa postavlja se na sutrašnji datum prema PostgreSQL poslužitelju. Zato novi SCD2 proizvod postoji prije datuma njegove prve prodaje. Ponovljeni test zadržava već unesene račune i njihove datume.

Staging dimenzija u 5b sadrži samo trenutačnu seriju promjena i zato može biti prazan. Dimenzije u shemi dbo zadržavaju cjelovit sadržaj i SCD2 povijest.

Prvo učitavanje 5b prepoznaje 3 nove stavke i 1 promijenjenu postojeću stavku. Promijenjeno zaglavlje zahtijeva obnovu prodaje na starom i novom datumu. Sve stare stavke tih datuma sudjeluju u ponovnom izračunu, pa se stari iznos ažurirane stavke ne pribraja drugi put.

CT verzija pomiče se tek nakon uspješnog učitavanja činjenice. Između zadataka 04_1b i 04_4b koristi se spremljena serija s jednim datumom promjene. Ako punjenje ne uspije, postojeće činjenice i kontrolna točka ostaju važeće, a serija je dostupna za ponavljanje. Kasnije izvorne promjene pripadaju sljedećoj seriji. Nakon isključivanja praćenja za novo CT punjenje ponovi 1b i 2b.

Brisanje stavke ili zaglavlja uklanja pripadajuću prodaju iz zahvaćenih dana. Povijesni dimenzijski ključevi kupaca i teritorija zadržavaju se radi postojećih činjenica. Brisanjem proizvoda zatvara se njegova aktualna SCD2 verzija.

## Provjereni rezultati

- Nakon prvih testova 5a i 5b ukupna količina je **60.417**, a ukupni iznos **29.359.094,840700**.
- Pri provjeri punjenja utvrđeno je **0 razlika** prema izvoru.
- Zbrojevi staginga i činjenice su jednaki.
- Četiri analitička upita su izvršena. Nedostajući mjeseci imaju iznos 0, a postotna promjena pri prethodnom iznosu 0 je NULL.
- Provjereni su prolaz bez novih promjena, I pa U istog retka, nova promjena nakon pripreme serije, pomicanje datuma, brisanje stavke i zaglavlja, rollback izvora i rollback činjenice, te odbijanje zastarjele verzije.
- Na kraju je CT isključen i spremljena CT verzija je NULL, kako nalaže zadatak 5.

SQL skripte zadržavaju postojeće Lab 4 procedure i korisničke SCD2 verzije. Povijesne oznake kategorija koje si ranije ručno mijenjao mogu se zato pojaviti u analitičkim rezultatima.
