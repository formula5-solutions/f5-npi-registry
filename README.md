# Formula5 NPI Registry

<p><img src="assets/banner.svg" alt="Formula5 NPI Registry" width="100%"></p>

<p><a href="https://app.snowflake.com/marketplace/listing/GZ1MOZT30L7/formula5-npi-master-data-geocoding"><img src="assets/get-it-on-snowflake.svg" alt="Get it on Snowflake Marketplace" height="56"></a></p>

Every provider in the CMS NPPES registry, one row per NPI, with specialty names, geocoded practice addresses and cleaned columns, refreshed monthly and shared live to your Snowflake account. This guide explains what the tables hold, how to get them, how to query them, how current they are and what the data does not tell you. It describes the product as of 30 November 2026.

## Set it up with an AI assistant

Copy the prompt below (the copy button is in its top-right corner) and paste it into ChatGPT, Claude, Copilot or any other chat assistant. It asks where your data lives, then walks you through adding the free tier to your Snowflake account, one step at a time. It never needs your passwords: you do the clicks, it tells you which.

```text
You are guiding me through installing the free tier of the Formula5 NPI Registry, a Snowflake Marketplace listing. Work one step at a time: ask one question, wait for my answer, then give me the next step. Keep each message short. Never ask for passwords, keys or other secrets. If I am stuck, point me to the full guide at https://github.com/formula5-solutions/f5-npi-registry or to info@formula5.com. Don't invent screens, buttons or SQL that are not below.

Facts about the product:
- Listing: https://app.snowflake.com/marketplace/listing/GZ1MOZT30L7/formula5-npi-master-data-geocoding (listing id GZ1MOZT30L7, provider Formula5). It is free and offered in every Snowflake region on AWS, Azure and Google Cloud.
- It arrives as a read-only shared database. Nothing is copied into my account, I pay no storage, and it refreshes itself.
- Getting it needs a role with the IMPORT SHARE and CREATE DATABASE privileges. By default only ACCOUNTADMIN has them.
- An X-Small warehouse is enough for every query.
- Premium tables are arranged separately by email to info@formula5.com with the Snowflake account identifier and region.
- Databricks and Microsoft Fabric are not self-serve; for those, write to info@formula5.com.

Steps:
1. Ask which data platform I use: Snowflake, Databricks, Microsoft Fabric, another one, or none yet.
   - Snowflake: ask which cloud (AWS, Azure or Google Cloud) and region my account is in, so you can tell me it is supported there (it always is). Go to step 2.
   - Databricks or Fabric: tell me to write to info@formula5.com. Also offer the Snowflake route: a Snowflake trial account (https://signup.snowflake.com) created on the same cloud and region as my other data. If I want that, help me choose the cloud and region, then go to step 2.
   - Another platform or none: offer the same Snowflake trial and help me choose the cloud and region closest to where I work. Then go to step 2.
2. Ask me to sign in to Snowsight and run: select current_role();
   - If it is not ACCOUNTADMIN, ask whether my role can import shares and create databases. If not, give me this for an ACCOUNTADMIN to run, with my role name filled in:
     grant import share on account to role <my_role>;
     grant create database on account to role <my_role>;
3. Tell me to open the listing link above while signed in to Snowsight (or open Marketplace and search for Formula5), then click Get.
   - In the dialog: keep or change the database name (suggest NPI_REGISTRY), choose which roles may query it, and accept the terms of use.
   - If I see Request instead of Get, or a message that the data is being prepared for my region, tell me to wait for Snowflake's notification and come back.
   - If there is no Get button at all, my role lacks the privileges from step 2, or my organization blocks the Marketplace; I should ask my Snowflake administrator.
4. Ask which other roles should query it, and give me, with the names filled in:
   grant imported privileges on database <database_name> to role <role>;
5. Have me check it works by running this in a worksheet with my database name filled in:
   select state_normalized, count(*) as providers
   from <database_name>.free.npi_dim
   where is_active
   group by state_normalized
   order by providers desc;
   It should return one row per state with a count of providers. When it does, we are done: tell me the tables are in the FREE schema, that NPI_DIM is the main table, and that the guide above has example queries.
```

## Terms

| Term | Meaning |
|---|---|
| NPI | National Provider Identifier, the 10-digit number CMS assigns to every US healthcare provider. |
| NPPES | National Plan and Provider Enumeration System, the CMS registry that issues NPIs and publishes them once a month as a full release, plus weekly change files. |
| provider | anyone registered in NPPES: a **practitioner** (entity type `1`, a person) or an **organization** (entity type `2`, such as a clinic, hospital, group or supplier). |
| release | one monthly NPPES file. Each release replaces the previous one in full. |
| primary location | the practice address on the provider's own NPPES record. It is the only address that is geocoded. |
| secondary location | any further practice address the provider reported. |
| taxonomy | a NUCC Health Care Provider Taxonomy code, which says what kind of provider someone is (for example `207WX0107X`, Retina Specialist). |
| deactivated stub | a deactivated NPI for which NPPES publishes only the number and its dates. About 3.6% of rows. |
| tier | the set of tables and columns you can read: **free** or **premium**. |

## Overview

The NPI Registry is a set of tables that holds every provider in the CMS NPPES registry, one row per NPI, cleaned, geocoded and refreshed every month. CMS publishes NPPES as one CSV of about 330 columns, with 15 taxonomy slots, 15 license slots and 50 identifier slots per provider. The registry turns that file into a relational model: `NPI_DIM` holds one row per NPI, and every repeated slot becomes rows in its own table. "Every provider licensed in Texas" is then a join, not a 15-way `UNION`.

```sql
select state_normalized, count(*) as providers
from <your_database>.free.npi_dim
where is_active
group by state_normalized
order by providers desc;
```

`<your_database>` is the name you gave the registry when you added it to your account. `free` is the schema of the free tier. `npi_dim` is the main table. `is_active` keeps providers whose NPI is not deactivated, and `state_normalized` is the practice state as a clean two-letter code.

On top of NPPES, the registry adds:

- **Specialty names.** Every taxonomy code comes with its NUCC label.
- **Coordinates.** The primary practice address is geocoded by the US Census Bureau.
- **Normalized columns.** Credential, state, postal code, gender, phone and fax each get a cleaned column beside the value NPPES sent. Cleaning removes punctuation and placeholder values and is never a guess: two different credentials are never merged into one.
- **Activity status.** `is_active` follows deactivations and reactivations, so an old deactivation date does not hide a provider who was reactivated.

### Free and premium

Both tiers read the same underlying tables, so a field present in both has the same value in both.

| | Free | Premium |
|---|---|---|
| Schema | `FREE` | `PREMIUM` |
| Tables | 8: `NPI_DIM` and the NPPES tables | all 12: the free 8 plus `IDENTITY_CLUSTERS`, `MEDICARE_UTILIZATION`, `LEIE`, `DOCTORS_CLINICIANS` |
| `NPI_DIM` columns | 57 | 73: the free 57 plus Medicare totals, exclusion status, shortage-area flags and an identity cluster id |
| Sources | CMS NPPES, NUCC taxonomy labels, US Census geocoder | also CMS Medicare utilization, HHS OIG exclusions, CMS Doctors and Clinicians with PECOS enrollment, HRSA shortage areas, HUD ZIP crosswalk |
| Cost | no fee from Formula5; you pay your own compute | by agreement with Formula5 |
| Licence | [terms of use](#terms-sources-and-attribution) | separate agreement |

### How the data reaches you

In Snowflake the registry is a share: your database is a read-only view of Formula5's tables, so nothing is copied into your account and you pay no storage. When a new release passes its tests, it appears in the same tables with no action on your side. See [Freshness and quality](#freshness-and-quality) for the schedule and what is checked.

## Getting the data

### Free tier in Snowflake

To be walked through these steps, use the prompt in [Set it up with an AI assistant](#set-it-up-with-an-ai-assistant).

You need a role that can add a Marketplace listing to the account. That means the `IMPORT SHARE` and `CREATE DATABASE` privileges, which by default only `ACCOUNTADMIN` has.

1. **Find the listing.** Open the [listing](https://app.snowflake.com/marketplace/listing/GZ1MOZT30L7/formula5-npi-master-data-geocoding) while signed in to Snowsight, or open **Marketplace** and search for Formula5.
2. **Get it.** Click **Get**. Keep or change the database name, and choose the roles that may query it.
3. **Query it.** Open a worksheet and run the query in the [overview](#overview), with your database name in place of `<your_database>`.

To let more roles query it later, run `grant imported privileges on database <your_database> to role <role>`. An X-Small warehouse is enough for every query in this guide.

Each column has a description and a type in Snowflake. Run `describe view <your_database>.free.npi_dim`, or open the table in Snowsight. Codes such as `entity_type_code` are text (`'1'`, not `1`); `is_active` and the premium flags are booleans.

### Premium tier

Premium access is arranged directly with Formula5. Write to info@formula5.com with your Snowflake account identifier and region. Premium data is provided under a separate agreement; the free terms do not cover it. Once access is granted, the premium tables are in the `PREMIUM` schema of the database you add.

### Other platforms

Snowflake is the only platform where the registry refreshes itself. For Databricks or Microsoft Fabric, write to info@formula5.com.

## The tables

Every table except `SOURCE_FRESHNESS` has an `NPI` column and joins to `NPI_DIM` on it. Child tables keep rows for deactivated NPIs, so join to `NPI_DIM` and filter on `is_active` when you want current providers only.

| Table | One row per | Tier |
|---|---|---|
| `NPI_DIM` | NPI | free, more columns in premium |
| `TAXONOMIES` | NPI and reported taxonomy code | free |
| `LICENSES` | NPI and state license | free |
| `PRACTICE_LOCATIONS` | secondary practice location; the primary one is on `NPI_DIM` | free |
| `OTHERNAMES` | alternate or "doing business as" organization name | free |
| `ENDPOINTS` | health IT endpoint, such as a FHIR server or Direct address | free |
| `OTHER_IDENTIFIERS` | NPI and issuer identifier; empty since CMS stopped filling these fields in November 2026 | free |
| `SOURCE_FRESHNESS` | the release in use (exactly one row) | free |
| `IDENTITY_CLUSTERS` | NPI that belongs to a group of NPIs likely held by one practitioner | premium |
| `MEDICARE_UTILIZATION` | NPI that billed Medicare fee-for-service | premium |
| `LEIE` | NPI on the federal exclusion list | premium |
| `DOCTORS_CLINICIANS` | NPI, Medicare enrollment, group and address | premium |

Every table built from NPPES carries `source_release`, the name of the NPPES release it came from. In the premium enrichment tables it names the NPPES release the NPIs were matched against, which can be older than the release in `NPI_DIM`; the vintage of the enrichment source itself is in its own date column.

### Columns

Columns marked **premium** are only in the `PREMIUM` schema.

<details>
<summary><code>NPI_DIM</code>: identity (15 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the 10-digit NPI. Unique. |
| `entity_type_code` | `1` for a practitioner, `2` for an organization. Null on deactivated stubs. |
| `replacement_npi` | the NPI that replaced this one when CMS reissued a number. Rare. |
| `ein` | Employer Identification Number, organizations only. NPPES never discloses it: a populated value is the literal `<UNAVAIL>`. |
| `organization_name` | legal business name, organizations only. |
| `last_name`, `first_name`, `middle_name` | practitioners only, mostly upper case as NPPES sends them. |
| `name_prefix`, `name_suffix` | practitioners only, for example `Dr.`, `Jr.`. |
| `credential` | credential text as NPPES sent it, for example `M.D.`. Practitioners only. |
| `credential_normalized` | `credential` without punctuation noise: `M.D.`, `MD.` and `M.D` all become `MD`. Two different credentials are never merged (`MD PHD` stays `MD PHD`). |
| `gender_code` | `M`, `F`, `X` or `U` as NPPES sent it. Practitioners only; may be blank. |
| `gender_code_normalized` | `gender_code` restricted to `M`, `F`, `X`, `U`; anything else is null. |
| `is_sole_proprietor` | `Y`, `N` or `X` (not answered), practitioners only. |

</details>

<details>
<summary><code>NPI_DIM</code>: organization (7 columns)</summary>

| Column | Meaning |
|---|---|
| `is_organization_subpart` | `Y` or `N`, organizations only. |
| `parent_organization_lbn` | legal business name of the parent organization, for subparts. |
| `parent_organization_tin` | parent's tax id. NPPES never discloses it: a populated value is the literal `<UNAVAIL>`. |
| `authorized_official_last_name`, `_first_name`, `_middle_name` | the person who signs for the organization. The official's phone number is left out on purpose. |
| `authorized_official_title` | that person's title, free text. |

</details>

<details>
<summary><code>NPI_DIM</code>: addresses and contact (20 columns)</summary>

| Column | Meaning |
|---|---|
| `address_line_1`, `city` | primary practice address. |
| `state` | primary practice state as NPPES sent it. |
| `state_normalized` | `state` with spelled-out US state names mapped to their two-letter code. Foreign and unrecognized values pass through. |
| `postal_code` | primary practice ZIP or ZIP+4 as NPPES sent it. |
| `postal_code_normalized` | `postal_code` with placeholders (`NONE`, `NA`, `UNKNOWN`, all zeros, all nines) set to null. Other malformed values pass through. |
| `practice_phone`, `practice_fax` | primary practice phone and fax as NPPES sent them. |
| `practice_phone_normalized`, `practice_fax_normalized` | digits only, a leading `1` dropped, kept only when exactly 10 digits remain; otherwise null. |
| `mailing_address_line_1`, `_line_2`, `mailing_city`, `mailing_state`, `mailing_postal_code`, `mailing_country_code` | business mailing address, which need not be where the provider sees patients. |
| `mailing_phone`, `mailing_fax` | mailing address phone and fax as NPPES sent them. |
| `mailing_phone_normalized`, `mailing_fax_normalized` | normalized the same way as the practice phone. |

</details>

<details>
<summary><code>NPI_DIM</code>: dates and status (7 columns)</summary>

| Column | Meaning |
|---|---|
| `enumeration_date` | the date CMS issued the NPI; never before 2005-05-23. |
| `certification_date` | the date the record was last certified to CMS. About half of rows have none. |
| `last_update_date` | the latest change NPPES recorded for this NPI. |
| `deactivation_date` | the latest deactivation. It can remain set after a reactivation, so use `is_active` to select current providers. |
| `reactivation_date` | set when a deactivated NPI was reactivated. |
| `deactivation_reason_code` | CMS publishes this column empty. |
| `is_active` | false when the NPI is deactivated and not reactivated since; true otherwise. Describes NPPES registration only, not licensure or practice. |

</details>

<details>
<summary><code>NPI_DIM</code>: specialty, locations and geocode (8 columns)</summary>

| Column | Meaning |
|---|---|
| `primary_taxonomy_code` | the taxonomy code the provider marked as primary. |
| `primary_taxonomy_label` | NUCC's name for that code, for example "Retina Specialist". |
| `additional_practice_location_count` | number of secondary locations, that is, rows in `PRACTICE_LOCATIONS`. The primary address is not counted. |
| `geocode_match_status` | `Match`, `No_Match` or `Tie` from the Census geocoder, for the primary address. Null on deactivated stubs. |
| `geocode_match_type` | `Exact` (matched as sent) or `Non_Exact` (interpolated). Null unless the status is `Match`. |
| `latitude`, `longitude` | primary address coordinates. Null unless the status is `Match`. |
| `source_release` | the NPPES release the row came from. |

</details>

<details>
<summary><code>NPI_DIM</code>: premium enrichment (16 columns · premium)</summary>

| Column | Meaning |
|---|---|
| `identity_cluster_id` | **premium.** Set when this NPI looks like one of several NPIs held by the same practitioner; see `IDENTITY_CLUSTERS`. Null for most NPIs. |
| `medicare_total_services` | **premium.** Medicare Part B services billed. Null when the NPI did not bill Medicare fee-for-service or CMS suppressed its row. |
| `medicare_total_submitted_charge_amount` | **premium.** Dollars submitted to Medicare. |
| `medicare_total_allowed_amount` | **premium.** Dollars Medicare allowed, before beneficiary cost-sharing. |
| `medicare_total_payment_amount` | **premium.** Dollars Medicare paid. |
| `medicare_total_beneficiaries` | **premium.** Distinct beneficiaries. Never under 11: CMS suppresses smaller counts. |
| `medicare_top_procedure_code`, `medicare_top_procedure_description` | **premium.** The HCPCS code with the most services among the lines CMS publishes, and its description. |
| `medicare_utilization_data_year` | **premium.** The claims year the Medicare columns cover. |
| `excluded_flag` | **premium.** True when the NPI is on the HHS OIG exclusion list. Null means no match, not "checked and cleared". |
| `exclusion_type`, `exclusion_date` | **premium.** OIG's authority code and date for the most recent exclusion action. The date can be a few days in the future. |
| `leie_extract_date` | **premium.** The date the exclusion list was downloaded. |
| `hpsa_primary_care_flag`, `hpsa_dental_flag`, `hpsa_mental_health_flag` | **premium.** True when the primary location is in an HRSA Health Professional Shortage Area of that discipline. Null means unknown, not "outside". |

</details>

<details>
<summary><code>TAXONOMIES</code> (6 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `taxonomy_code` | a reported NUCC taxonomy code. |
| `taxonomy_label` | NUCC's name for the code. |
| `taxonomy_group` | the state taxonomy group, when reported. Rarely set. |
| `is_primary` | true for the one row matching `NPI_DIM.primary_taxonomy_code`. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>LICENSES</code> (4 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `license_number` | a state license number as reported. Placeholders (`PENDING`, `NA`, `N/A`, `NONE`, `TBD`, all zeros) are left out. Reported, not verified by a licensing board. |
| `license_state` | the two-letter state that issued it. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>PRACTICE_LOCATIONS</code> (11 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `address_line_1`, `address_line_2`, `city`, `postal_code`, `country_code` | the secondary address. Not geocoded. |
| `state` | as NPPES sent it; a few hundred rows carry a spelled-out name or a foreign region. There is no normalized state here. |
| `phone`, `phone_extension`, `fax` | contact for this location, as reported. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>OTHERNAMES</code> (5 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the organization. |
| `other_organization_name` | the alternate name, free text. |
| `other_organization_name_type_code` | NPPES's code for the kind of name, such as doing business as or former legal name. |
| `created_date` | the earliest date NPPES recorded this name. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>ENDPOINTS</code> (20 columns)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `endpoint_type`, `endpoint_type_description` | the protocol, for example `DIRECT` or `FHIR`, and its name. |
| `endpoint` | the address itself: a Direct address, a FHIR base URL and so on. |
| `endpoint_description` | free-text description, when given. |
| `use_code`, `use_description`, `other_use_description` | how the endpoint is used. |
| `content_type`, `content_description`, `other_content_description` | what content it exchanges. |
| `affiliation` | `Y` when the endpoint belongs to an affiliated organization rather than the provider. |
| `affiliation_legal_business_name` | that organization's name. |
| `affiliation_address_line_1`, `_line_2`, `_city`, `_state`, `_country`, `_postal_code` | that organization's address. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>OTHER_IDENTIFIERS</code> (6 columns · empty)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `other_identifier` | an identifier from another issuer. |
| `other_identifier_type_code` | `01` other, `02` Medicaid, `04` Medicare UPIN, `05` Medicare NSC, `06` Medicare OSCAR/Certification, `07` Medicare PIN. |
| `other_identifier_state`, `other_identifier_issuer` | the state and issuer, when given. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>SOURCE_FRESHNESS</code> (6 columns · one row)</summary>

| Column | Meaning |
|---|---|
| `base_release` | the NPPES release you are reading. |
| `source_last_update_date` | the newest `last_update_date` in that release. |
| `source_age_days` | days from `source_last_update_date` to the build. |
| `checked_at` | when Formula5 last asked CMS whether a newer release exists. |
| `newer_release_available` | whether that check found one. |
| `last_delta_applied` | reserved for weekly updates; always null today. |

</details>

<details>
<summary><code>IDENTITY_CLUSTERS</code> (4 columns · premium)</summary>

| Column | Meaning |
|---|---|
| `npi` | an NPI in a cluster. Each NPI is in at most one cluster. |
| `identity_cluster_id` | shared by every NPI in the cluster. It can change between releases, so do not store it as a permanent key. |
| `match_rule` | `name_address`: same first name, last name, suffix, practice street and postal code, with no conflicting middle initial or gender. `name_license`: same name and the same license number in the same state, for NPIs the first rule did not group. |
| `source_release` | the NPPES release. |

</details>

<details>
<summary><code>MEDICARE_UTILIZATION</code> (10 columns · premium)</summary>

| Column | Meaning |
|---|---|
| `npi` | the provider. |
| `medicare_total_services`, `_submitted_charge_amount`, `_allowed_amount`, `_payment_amount`, `_beneficiaries` | totals across every HCPCS code billed; as on `NPI_DIM`. |
| `medicare_top_procedure_code`, `medicare_top_procedure_description` | the code with the most services, and its description. |
| `medicare_utilization_data_year` | the claims year. |
| `source_release` | the NPPES release the NPIs were matched against. |

</details>

<details>
<summary><code>LEIE</code> (6 columns · premium)</summary>

| Column | Meaning |
|---|---|
| `npi` | the excluded provider. |
| `excluded_flag` | always true here. |
| `exclusion_type`, `exclusion_date` | OIG's authority code and date for the most recent action. |
| `leie_extract_date` | the date the list was downloaded. |
| `source_release` | the NPPES release the NPIs were matched against. |

</details>

<details>
<summary><code>DOCTORS_CLINICIANS</code> (28 columns · premium)</summary>

| Column | Meaning |
|---|---|
| `npi` | the clinician. One or more rows per NPI: one per enrollment, group and address. |
| `ind_pac_id` | the clinician's Medicare PECOS associate id, the same across all their enrollments. |
| `ind_enrollment_id` | the Medicare enrollment id of this row. |
| `org_pac_id`, `facility_name`, `org_member_count` | the group practice, its legal name and number of enrolled clinicians. Null without a group. |
| `address_line_1`, `address_line_2`, `city`, `state`, `postal_code`, `phone` | the practice address for this enrollment. |
| `address_line_2_suppressed` | set when CMS withheld `address_line_2`. |
| `address_id` | CMS's id for the address, shared by every clinician there. |
| `primary_specialty`, `secondary_specialties` | Medicare specialties, not NUCC taxonomy. |
| `medical_school`, `graduation_year` | from PECOS; `OTHER` for a school not on CMS's list. |
| `telehealth_flag` | true when CMS marks the clinician as offering telehealth; null otherwise. |
| `individual_assignment`, `group_assignment` | `Y` accepts Medicare-approved amounts in full, `M` decides per claim. |
| `provider_type_code`, `provider_type_description` | PECOS enrollment type and specialty, for example `14-80`. This and the next two columns are null when PECOS has no row for the enrollment. |
| `enrollment_state` | the state of the enrollment, which can differ from the practice state. |
| `multiple_npi_flag` | true when the enrollment has more than one NPI; only one is listed. |
| `dac_extract_date`, `pecos_extract_date` | the dates the CMS and PECOS files were downloaded. |
| `source_release` | the NPPES release the NPIs were matched against. |

</details>

## Querying the registry

The examples use the free schema unless they need premium columns. Select your database in the worksheet first, or prefix each table with it.

### Selecting current providers

Filter on `is_active`, not on `deactivation_date`. A reactivated NPI keeps its old deactivation date.

```sql
select entity_type_code, count(*) as providers
from free.npi_dim
where is_active
group by entity_type_code;
```

### Finding providers by specialty

`NPI_DIM.primary_taxonomy_code` holds the one specialty each provider marked as primary. To include providers who report a specialty as secondary, use `TAXONOMIES`. This query finds every active provider who reports any ophthalmology code (codes starting `207W`):

```sql
select distinct d.npi, d.first_name, d.last_name, d.organization_name
from free.taxonomies t
join free.npi_dim d on d.npi = t.npi
where t.taxonomy_code like '207W%'
  and d.is_active;
```

### Mapping providers

Only primary addresses have coordinates, and only when `geocode_match_status = 'Match'`. About 13% of rows have none, so a map or a distance query silently drops them unless you count them separately.

```sql
select npi, primary_taxonomy_label, city, state_normalized, latitude, longitude
from free.npi_dim
where is_active
  and primary_taxonomy_code = '207WX0107X'
  and geocode_match_status = 'Match';
```

### Listing every practice address

The primary address is on `NPI_DIM`; secondary ones are in `PRACTICE_LOCATIONS`. Union them for a full list:

```sql
select npi, address_line_1, city, state_normalized as state, postal_code, 'primary' as kind
from free.npi_dim
where is_active and address_line_1 is not null
union all
select l.npi, l.address_line_1, l.city, l.state, l.postal_code, 'secondary'
from free.practice_locations l
join free.npi_dim d on d.npi = l.npi
where d.is_active;
```

### Licenses and endpoints

Child tables join on `npi`. Every active provider holding a Texas license, and the FHIR endpoints of active providers:

```sql
select d.npi, d.first_name, d.last_name, l.license_number
from free.licenses l
join free.npi_dim d on d.npi = l.npi
where l.license_state = 'TX' and d.is_active;

select d.npi, coalesce(d.organization_name, d.last_name) as name, e.endpoint
from free.endpoints e
join free.npi_dim d on d.npi = e.npi
where e.endpoint_type = 'FHIR' and d.is_active;
```

### Premium enrichment

Read each premium field with its meaning of null in mind:

- **Medicare.** Null means the provider did not bill Medicare fee-for-service or CMS suppressed the row (fewer than 11 beneficiaries). In November 2026, 13.1% of NPIs have figures.
- **Exclusions.** Null means no match on the OIG list, not that the provider was checked and cleared. Before any exclusion decision, check OIG's own search.
- **Shortage areas.** Null means unknown, not outside a shortage area. Each discipline's flag can be null on its own.
- **Identity clusters.** A cluster is matching evidence. It does not say which NPI is the real one, and its id can change between releases.
- **Enrollment.** `DOCTORS_CLINICIANS` can have several rows per NPI; aggregate it before joining it to `NPI_DIM`, or row counts multiply.

The highest-volume Medicare billers, with the claims year:

```sql
select npi, primary_taxonomy_label, state_normalized,
       medicare_total_services, medicare_total_payment_amount,
       medicare_utilization_data_year
from premium.npi_dim
where is_active and medicare_total_services is not null
order by medicare_total_services desc
limit 100;
```

Active practitioners by primary-care shortage area flag, with unknowns counted apart:

```sql
select hpsa_primary_care_flag, count(*) as providers
from premium.npi_dim
where is_active and entity_type_code = '1'
group by hpsa_primary_care_flag;
```

Group memberships per clinician, aggregated first so the join stays one row per NPI:

```sql
select d.npi, d.last_name, d.medicare_total_services, c.groups
from premium.npi_dim d
join (
    select npi, count(distinct org_pac_id) as groups
    from premium.doctors_clinicians
    group by npi
) c on c.npi = d.npi
order by c.groups desc
limit 100;
```

## Freshness and quality

CMS publishes a full NPPES release each month. Formula5 rebuilds the whole registry from the newest release at 03:00 UTC on the 1st and the 15th of each month, so a new CMS release reaches you within about two weeks. Each build runs 251 data tests. They cover NPI check digits, keys, formats and rules across columns, and, across the whole release, row counts and plausibility ratios such as the geocode match rate. 185 of them block the release when they fail; the other 66 report gaps in the source without blocking. A blocked build, or a failure to load any enrichment source, holds the whole release back, free tier included, and you keep the previous one.

To see what you are reading:

```sql
select base_release, source_age_days, checked_at, newer_release_available
from free.source_freshness;
```

`base_release` names the release. `checked_at` moves forward with every successful build, so it is normally up to 16 days old. If it is older than that, builds are failing or have stopped; write to info@formula5.com. `newer_release_available = true` means CMS has a newer release than the one you are reading; it appears once it is built and has passed its tests.

`SOURCE_FRESHNESS` describes NPPES only. The enrichment sources have their own schedules: check `medicare_utilization_data_year`, `leie_extract_date`, `dac_extract_date` and `pecos_extract_date` for the premium data.

> [!WARNING]
> Tables are replaced one after another, not all at once, and a refresh has no rollback. During a refresh, and until the next successful one if a refresh stops part-way, `NPI_DIM` and its NPPES child tables can come from different releases. If that matters, check that `source_release` on `NPI_DIM` and on the NPPES tables you join equals `SOURCE_FRESHNESS.base_release`.

## Limits

- **Current release only.** Each refresh replaces the previous month. Earlier releases are not kept, so history (who changed address, when) has to be captured on your side.
- **Up to about a month behind NPPES.** CMS also publishes weekly change files; the registry does not apply them yet.
- **Primary address only is geocoded.** Secondary locations have no coordinates, and a geocode match does not prove the provider works at that address.
- **Addresses can mislead.** A practice address can belong to an employer rather than the place a provider sees patients, and it can be a home address.
- **Latest event only.** NPPES keeps only the most recent deactivation and reactivation date for an NPI.
- **Reported, not verified.** Licenses, specialties and status are what providers reported to CMS. They do not establish licensure, credentialing or eligibility.
- **No patient data.** The registry holds provider records only.
- **No service promise.** The free tier is provided as is, with no warranty of accuracy, completeness or currency, no fixed refresh date, no uptime commitment and no support response time. Formula5 may change or withdraw the listing; the terms of use give the details, including the limit on liability.

## Terms, sources and attribution

**Licence.** The free tier is licensed under the Formula5 NPI Registry terms of use, which you accept when you get the listing; the terms, privacy notice and source notices are linked from the listing. The licence is non-exclusive, non-transferable and royalty-free, for businesses and researchers. You may use it for internal business, research and analytical work, including commercial analysis, combine it with your own data and share results derived from it. You may not resell, sublicense or publish the dataset, or any table or substantial part of it, as a data product. Premium data is covered only by a separate agreement.

**Your responsibilities.** Comply with privacy, marketing and other applicable law. Check information against authoritative sources before clinical, credentialing, coverage, eligibility, payment or exclusion decisions. Do not use the data to harass, threaten or surveil anyone, to commit fraud, to market to individuals at home addresses or personal numbers, or to call or text without the consent the law requires. Do not publish practitioners' home-address coordinates.

| Source | Publisher | Used for | Rights |
|---|---|---|---|
| NPPES monthly release | CMS | provider records, every free table | public domain |
| Batch geocoder | US Census Bureau | coordinates and match status | public domain |
| Health Care Provider Taxonomy Code Set v26.1 | NUCC, copyright AMA | taxonomy labels | used with permission; not public domain |
| Medicare Physician & Other Practitioners | CMS | Medicare columns (premium) | public domain |
| Doctors and Clinicians; PECOS enrollment | CMS | `DOCTORS_CLINICIANS` (premium) | public domain |
| List of Excluded Individuals/Entities | HHS OIG | exclusion columns (premium) | public domain |
| Shortage area boundaries | HRSA | shortage-area flags (premium) | public domain |
| Publication 28, state names and abbreviations | USPS | `state_normalized` | public domain |
| ZIP code crosswalk | HUD | shortage-area flags for addresses that did not geocode (premium) | HUD USER terms |

**Attribution.** Credit NPPES as "Source: CMS NPPES, release" followed by the value of `SOURCE_FRESHNESS.BASE_RELEASE`. None of the agencies above endorses Formula5 or the registry.

> [!NOTE]
> Taxonomy labels are copyright 2026 American Medical Association on behalf of the NUCC, used with permission for distribution in the United States. Do not change the codes or labels beyond formatting. Extract or republish them only as a minor part of your own outputs, with the NUCC notices attached. Do not use the AMA or NUCC names to promote a product or imply endorsement. Any other use needs permission from the AMA.

**Contact.** Questions, reported errors and privacy requests go to info@formula5.com. Do not send patient records or passwords. To correct a provider's own record, the provider updates it in [NPPES](https://nppes.cms.hhs.gov/); the change reaches the registry with the next release.
