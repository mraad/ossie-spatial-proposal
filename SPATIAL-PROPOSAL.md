# Spatial semantics in Ossie: an ArcGIS view on discussions #69 and #114

Draft of 2026-12-06. The short reply is posted on #114:
https://github.com/apache/ossie/discussions/114#discussioncomment-20183358.
Targets Apache Ossie `0.3.0.dev0`. A one-page summary: https://claude.ai/artifact/N9yYTNnGJzpa4qQPdgTqjb

This document moves our earlier prototype to Ossie `0.3.0.dev0`. It settles the prototype with
CARTO's proposal in #114 and CARTO's blog post of 2026-07-21.

## 1. Summary

CARTO and ArcGIS have each put spatial metadata into Ossie vendor extensions. The two shapes
describe the same facts. Ossie's own vendor registry says that metadata that more than one vendor
needs belongs in the spec. This proposal gives one shape for both, and adds what ArcGIS data needs.

The asks, smallest first:

1. **Register three tokens.** Vendor `ESRI`, dialect `DUCKDB`, and the shared profile name
   `OSSIE_GEO` (§6). The first two are two-file changes, as CARTO's #857 was.
2. **One spatial descriptor on a field.** `dimension.spatial` with `type`, `multi`, `has_z`, `has_m`,
   a horizontal CRS and an optional vertical CRS, or a grid `index`. New data types `Geometry` and
   `Geography`. This is CARTO's "minimal core" plus the facts that 55% of our layers need.
3. **Valid time on a dataset.** `valid_time` and named `periods`, as a SQL:2011 application-time
   period: half-open, `[start, end)`. An optional `end_inclusive` marks data that stores the last
   valid day.
4. **Relationships on a predicate.** A `spatial` and/or `temporal` join in place of key columns,
   with an optional predicate, and a new cardinality `ManyToMany`.
5. **Spatial functions in `OSSIE_SQL_2026`.** A small SQL/MM Part 3 set, so that a spatial metric
   can be portable.
6. **A defined formula grammar for ontology expressions.** Today no spatial or temporal relation can
   be derived in a form that Ossie's reference tooling accepts.

Asks 1 to 4 are one spec pull request each, or one together. Ask 5 changes the expression language.
Ask 6 goes to the ontology working group. We suggest that CARTO and we co-author asks 2 to 4.

## 2. Why the spec, and why now

- **The registry says so.** `extensions/vendors.md`: "Metadata that more than one vendor needs
  belongs in the core specification, where it has defined semantics, and not in an extension
  payload." CARTO (registered in #857) and ArcGIS (§9) both carry geometry type, CRS and spatial
  relations in their own payloads. A third vendor on #114 (2026-08-28) ships spatial custom
  attributes and asked for a common form.
- **Consumers drop the payloads.** NVIDIA Auto Ontology imports Ossie through the `nvidia` converter
  of `apache/ossie-converters`. In its source (pin `ba8c7b8` and `main` `0180d94`), the SQL type map
  has no entry for a geometry column, and the reader skips every extension that is not its own
  vendor's. So the `ESRI` geometry type and CRS do not reach the agent.
- **`0.3.0.dev0` makes it urgent.** Three changes in `0.3.0.dev0` meet spatial data directly:
  - Relationship `cardinality` (#794): "Absent means `ManyToOne`." A spatial or temporal join is
    many-to-many. With no `ManyToMany` value, a correct predicate relationship cannot be written.
  - `nonportable_dialects` (#817): every expression that is not `OSSIE_SQL_2026` is opaque, and an
    implementation MAY ignore it. `OSSIE_SQL_2026` has no spatial function. Thus every spatial
    metric is now one that a consumer may ignore.
  - Extended metadata (#287): `display_name`, `hidden` and `default_aggregation` are portable homes
    for ArcGIS field aliases and hidden fields. They have no weighted average, which rate fields
    need (§6.3).

## 3. What ArcGIS data contains (measured)

We scanned the top-level file geodatabase of each ArcGIS Pro project on one machine (31 projects,
47 geodatabases), and separately the PODS pipeline database `PODS_FirstPipe_2026.gdb`. GDAL 3.x
`OpenFileGDB` read them.

| Fact | 47 geodatabases | PODS |
|---|---|---|
| Feature classes / tables | 202 / 93 | 48 / 25 |
| Geometry has Z | 109 (54%) | 48 |
| Geometry has M (linear referencing measures) | 84 (42%) | 45 |
| Z or M | 112 (55%) | 48 |
| Multipart type (multi line, multi polygon) | 108 (53%) | 23 |
| Vertical CRS on Z | 42 | 48 (NAVD88 height, US survey feet) |
| Horizontal CRS with no EPSG code | 9 (2 projects; best EPSG match 50% or none) | 0 |
| Coded-value / range domains | 428 / 25 | 148 / 4 |
| Relationship classes | 46, all one-to-many | 112, all one-to-many |
| Point layers with a `MEASURE` field (linear events) | not measured | 23 |
| Valid-time pair (`from_date`, `to_date`) | not measured | 71 of 73 |
| Editor tracking dates (`created_date`, `last_edited_date`) | not measured | 72 of 73 |

What this means for a spatial descriptor:

- `type` + `srid` (CARTO's minimal core) describes 45% of these layers completely. The other 55%
  also need `has_z` / `has_m`. An agent that writes 2D SQL on a `PointZM` column, or reads Z in
  metres when it is in US survey feet, gets a wrong answer.
- An integer EPSG `srid` cannot name 9 of the 202 CRSs, and cannot carry a vertical datum.
  The PODS project file writes `"vcsWkid": 105703` (ESRI:105703, NAVD88 height in US survey feet;
  the EPSG code is 6360). So even the vertical CRS that ArcGIS writes is not an EPSG code.
- 109 layers have Z and 42 have a vertical CRS. So `has_z` must not depend on a vertical CRS.
- 71 of the 73 PODS tables carry a `from_date` and `to_date` pair. That is valid time. 72 carry
  editor tracking dates. That is transaction time. A model must tell an agent which is which.
- The PODS project file sets `startTimeField: FROM_DATE` and `endTimeField: TO_DATE` in two places.
  Another project file names its time zone as `SA Western Standard Time`, a Windows name.
- Coded-value domains matter to text-to-SQL, but they are not spatial. We will raise them under #55
  (semantic field types), not here.

Earlier work applied the prototype to more ArcGIS projects. §4 to §6 answer the gaps that the spec
must answer: the CRS of each source, named periods, grid cell encoding, geodesic distance, null
geometry, Z values and geographic levels.

## 4. The core proposal

### 4.1 One spatial descriptor on a field

```yaml
- name: geometry
  expression: {sql: geometry}
  datatype: Geometry             # new DataType values: Geometry, Geography
  dimension:
    spatial:
      type: point                # point | line | polygon | geometry | spatial_index
      multi: false               # may hold multipart values
      has_z: true
      has_m: true
      srid: 4326                 # EPSG code of the horizontal CRS
      vertical_srid: 6360        # EPSG code of the vertical CRS of Z; optional
                                 # or vertical_crs: "ESRI:105703"
```

```yaml
- name: h3
  expression: {sql: h3}
  datatype: String               # a grid cell keeps its stored type
  dimension:
    spatial:
      type: spatial_index
      index: {system: h3, resolution: 8, encoding: hex}   # h3 | quadbin | s2 | geohash; hex | uint64
```

Rules:

- The presence of `dimension.spatial` makes the field spatial. Its absence means not spatial. This is
  #114's rule.
- `type` other than `spatial_index` requires `datatype` `Geometry` or `Geography`. `spatial_index`
  requires `index` and a non-spatial `datatype`.
- `srid` describes the column in the dataset's `source`, not an upstream copy. One project stores
  its layers in EPSG:3857 in the geodatabase and in EPSG:4326 in the warehouse.
- `Geography` means geodesic semantics on the ellipsoid of `srid`. BigQuery has only `GEOGRAPHY`.
  Snowflake and PostGIS have both types.
- A CRS with no EPSG code: `crs: "ESRI:102039"` in place of `srid`, an `AUTHORITY:CODE` string.
  Exactly one of `srid` and `crs`. `ESRI:102039` (USA Contiguous Albers, USGS version) is the CRS of
  two layers in our scan, with NAVD88 height as the vertical CRS. See §10, question 2.
- The vertical CRS has the same two forms: `vertical_srid`, or `vertical_crs` as an `AUTHORITY:CODE`
  string. ArcGIS writes `ESRI:105703` (§3). `has_z` with no vertical CRS is valid.
- Coordinates are in x, y order (longitude or easting first), as the stored column has them. The
  axis order of the EPSG definition does not apply. DuckDB 2.0.0 raises an error on `ST_Transform`
  when the caller does not state the axis order.
- `encoding` is needed because one H3 cell can be stored as a hex string or as a 64-bit integer.
  A join between the two fails on the cast.

What we leave out of the first pull request, as #114 suggests: rasters, rendering hints, and
`rollup_resolutions` (a grid's parents follow from `system` and `resolution`).

### 4.2 Valid time on a dataset

```yaml
- name: Wells
  valid_time: {start: entry_date, end: completion_date}   # or {instant: field}
  periods:                                                  # optional named periods
    production: {start: production_start_date, end: production_last_date, end_inclusive: true}
```

- ArcGIS time-aware layers state a start field and an end field, or one field for an instant. They
  map one to one.
- **Bounds.** A valid time is half-open, `[start, end)`, as a SQL:2011 period. The start instant
  belongs to the row. The end instant does not. So two successive versions of a row share no instant.
- An instant is the single point in time. It belongs to a period at the start, and not at the end.
- **Predicates.** The 13 Allen relations compare end points, so the bounds do not change them. The
  bounds change `intersects` and `disjoint`: two periods that only meet do not intersect.
- **Inclusive end dates.** Much data stores the last valid day. One project has 423,520 distinct
  contract periods with date-only bounds. 49% of the end dates are the last day of a month, and 2%
  are the first. A following contract at the same site begins the day after the end date 2,667
  times, and on the end date 235 times. No PODS database that we have fills `to_date`.
- **`end_inclusive`.** Such a dataset sets `end_inclusive: true` on its `valid_time` or period. The
  default is `false`, the half-open form. Only the end has the option: the start is always included.
  - On a `Date` field, the row is valid through the whole end day. A consumer reads `end + 1 day`.
    `<=` is not enough: a `DateTime` period that starts at 14:00 on the end day intersects it.
  - On a `DateTime` or `DateTimeTz` field, the end instant is included. A consumer compares that end
    with `<=`.
  - A consumer applies the setting to each side before it tests a predicate. So two datasets with
    different settings compare correctly.
  - PostgreSQL does the same. Its range types take inclusive or exclusive bounds, and `daterange`
    stores the canonical form `[)`.
  - The key states a fact about the data. An agent reads it and writes `<=` or `<`. The other way is
    a computed field, `DATEADD(day, 1, coverage_end_date)`, which hides that fact in an expression.
- A null bound is open. A null geometry satisfies no predicate.
- **Data types.** The fields are `Date`, `DateTime` or `DateTimeTz`. A predicate between a `DateTime`
  and a `DateTimeTz` has no defined answer. We suggest that the validator warns.
- **Time zone.** An ArcGIS `Date` field holds no zone. The layer names it. Ossie's `DateTime` has no
  zone, and no key holds one (§10, question 4).
- Valid time belongs to the row, as a SQL:2011 period belongs to the table. So a relationship names
  no time fields. It names a period only when the dataset has more than one.
- `dimension.is_time` stays as it is: it marks a time axis for grouping, not the validity of a row.
- Transaction time (ArcGIS editor tracking, archiving, branch versioning) is a separate topic. It is
  on 72 of the 73 PODS tables, so it will come.
- Left out: a time on each vertex of a track.

### 4.3 Relationships on a predicate

```yaml
relationships:
- name: wells_near_pipelines
  from: Wells
  to: Pipelines
  cardinality: ManyToMany
  spatial: {from_field: geometry, to_field: geometry, predicate: within_distance, distance: 500, unit: m}
- name: concurrent_drilling
  from: Wells
  to: Wells
  cardinality: ManyToMany
  spatial: {from_field: geometry, to_field: geometry, predicate: within_distance, distance: 2, unit: km}
  temporal: {predicate: during}            # over valid_time; from_period / to_period name a period
- name: pipelines_discoveries
  from: Pipelines
  to: Discoveries
  cardinality: ManyToMany
  spatial: {from_field: geometry, to_field: geometry}   # a potential join; no predicate
```

- **The predicate is optional.** This answers pramsey on #69: two geometry columns that can be joined
  is useful by itself, and authors must not list every predicate.
- **Direction.** A predicate reads from `from` to `to`. With `within`, the `from` geometry is within
  the `to` geometry. With `spatial` and `temporal` together, both must hold.
- **Spatial predicate names.** `equals`, `disjoint`, `intersects`, `touches`, `crosses`, `within`,
  `contains`, `overlaps`, `covers`, `covered_by`, `within_distance`, or a DE-9IM `relate` pattern in
  place of a name.
- **Temporal predicate names.** Allen's 13 relations: `before`, `after`, `meets`, `met_by`,
  `overlaps`, `overlapped_by`, `starts`, `started_by`, `during`, `contains`, `finishes`,
  `finished_by`, `equals`. Also `intersects`, `disjoint` and `within_time`. These need comparisons
  and `DATEDIFF` only, which `OSSIE_SQL_2026` has.
- **Distance.** `within_distance` needs `distance`. `unit` is `m` (the default), `km`, `ft`, `mi` or
  `nmi`. It is geodesic distance on the ellipsoid. An implementation may approximate it in a local
  projected CRS, but no projected CRS fits worldwide data. `within_time` needs `duration`. Its
  `unit` is `s` (the default), `min`, `h` or `d`.
- **Two dimensions.** Predicates and distances are two-dimensional. Z and M take no part. In DuckDB
  2.0.0, `ST_Distance` from `POINT Z (0 0 0)` to `POINT Z (3 4 12)` is 5.
- **Different CRSs.** The two fields can have different CRSs. The consumer transforms one before the
  test. The descriptor gives it both CRSs.
- **Grid fields.** Two grid fields with the same `system`, `resolution` and `encoding` join as key
  columns. A join between a geometry and a grid cell is for the grid follow-up.
- **Cardinality.** Add `ManyToMany` to `Cardinality`. Require it on a relationship with no key
  columns. A consumer that plans joins for metrics (Layer 3) must not follow a `ManyToMany`
  relationship implicitly, because it multiplies rows.
- **Key relationships can need it too.** A geodatabase relationship class can be many-to-many
  through an attributed table. None of the 158 relationship classes that we scanned is.
- **Predicate legality.** `crosses` is undefined for two polygons. We suggest that the validator warns
  on an undefined pair. The spec states the definition only.

### 4.4 Spatial functions in `OSSIE_SQL_2026`

A RECOMMENDED SQL/MM Part 3 set: `ST_Intersects`, `ST_Contains`, `ST_Within`, `ST_Touches`,
`ST_Crosses`, `ST_Overlaps`, `ST_Covers`, `ST_CoveredBy`, `ST_Equals`, `ST_Disjoint`,
`ST_Relate(a, b, pattern)`, `ST_DWithin`, `ST_Distance`, `ST_Transform`, `ST_Area`, `ST_Length`,
`ST_X`, `ST_Y`, `ST_Z`, `ST_M`.

- PostGIS has each of these functions. DuckDB 2.0.0 (spatial extension `a3dbcd1781`) has each except
  `ST_Relate`. We have not checked BigQuery, Snowflake and Databricks. `extensions/function_mappings.md`
  is the place for the mappings, and it will show the gaps.
- Because DuckDB has no `ST_Relate`, a relationship with a DE-9IM `relate` pattern (§4.3) is a
  capability that some engines do not have. The named predicates have no such gap.
- `ST_DWithin`, `ST_Distance`, `ST_Length` and `ST_Area` on `Geography` are geodesic. On `Geometry`
  they use the units of the CRS. An agent that does not know which one it has gets degrees or the
  wrong unit.
- Until this lands, our metrics are DuckDB or PostgreSQL SQL in `nonportable_dialects`. The
  `nvidia` converter reads `nonportable_dialects`. They are not portable.

## 5. Spatial and temporal rules in the ontology

Our generator writes an ontology with a `Feature` concept (DE-9IM relations, GeoSPARQL IRIs) and a
`TemporalEntity` concept (Allen relations, OWL-Time IRIs). Rules are `derived_by` concepts, for
example `EXISTS ( Wells.within_distance(InServiceGasPipeline, 500.0) )`.

Ossie's `validate.py` passes our ontology and its standalone mapping. Ossie's ontology converter
(`apache/ossie-converters`, `ontology`) does not accept them, for three reasons:

1. Its formula grammar has no function call. `ST_Relate(...)`, `COALESCE(...)` and `EXTRACT(...)`
   are read as unknown names. So no spatial or temporal relation can be derived.
2. It has no parenthesised formula, no `IS NULL`, no `LIKE`, and no `TIMESTAMP` literal.
3. It requires that a concept and a dataset never share a name (`Wells`).

`ontology/ontology.md` states none of these rules. Its examples use `==` for equality, and we changed
our generator to `==` and `!=`. The asks:

- **Define the expression grammar of `derived_by` and `requires` in the ontology spec**, or say that
  it is `OSSIE_SQL_2026` over roles. Then the functions of §4.4 are available to rules at no cost.
- **Publish a reference geo ontology** (`Feature`, `Geometry`, `TemporalEntity`, with GeoSPARQL and
  OWL-Time IRIs), so that each document does not define its own. The ontology spec has `prefixes`
  but no import, so it can start as an example and conformance text.
- **ArcGIS subtypes and layer definition queries are concepts.** A subtype (`content_type = 2`, a gas
  well) and a layer with a definition query are an `extends` concept with a `derived_by`. This needs
  no change to the spec, only the grammar above.

## 6. Profile: documented now, promoted later

Our writer carries the profile in a second extension, `OSSIE_GEO`. The name is vendor-neutral, so
that CARTO, Esri and others can write the same keys before they are in core. We ask the project to
reserve it (ask 1; §10, question 9).

### 6.1 Use the homes that `0.3.0.dev0` already has

| ArcGIS | Ossie `0.3.0.dev0` |
|---|---|
| Field alias | `display_name` |
| Field hidden from users (ArcGIS field visibility) | `extended_metadata.hidden` |
| Layer description, field hints, sample values | `description`, `ai_context.instructions`, `ai_context.sample_values` |
| Measure units of a field | `unit` under discussion #42 (native units) |

### 6.2 Linear referencing (ArcGIS Pipeline Referencing, Roads and Highways, PODS)

M values and event tables locate features by a route and a measure. In PODS, all 48 feature classes
have Z, 45 have M, and 23 point layers carry a `MEASURE` field. Proposed profile keys:

```yaml
dimension:
  linear_reference: {network: engineering_stationing, route_field: route_id, measure_field: measure}
  # a line event: from_measure_field and to_measure_field in place of measure_field
```

A route-and-measure join is a relationship of its own kind. We propose it for a later pull request,
after the predicate relationships.

### 6.3 Aggregation of spatial values

CARTO's #69 asks for population-weighted averages when rates roll up. GIS calls these values
*intensive* (rates, densities: weight them) and *extensive* (counts, totals: sum them).
`0.3.0.dev0` has `default_aggregation` with no weighted form. Proposed:
`default_aggregation: weighted_avg` with `weight_field`, which is not spatial and helps every model.

### 6.4 Geographic levels

An administrative hierarchy (for example region ⊃ district ⊃ block) holds by name and by
containment. CARTO puts
`geographic_level` and its parent and children on a field. We suggest a dataset-level
`geographic_level`, and the hierarchy itself from #21 (dimension hierarchies), so that geographic and
other hierarchies share one form.

## 7. The two shapes, settled

CARTO's discussion and blog use three variants. This table maps each key to the proposed one.

| CARTO (#114 schema / #114 example 2 / blog) | Proposed | Note |
|---|---|---|
| `dimension.spatial_data` / `dimension.spatial` / extension `spatial_data` | `dimension.spatial` | #114 rule kept: presence = spatial |
| `type`: point, polygon, line, raster, spatial_index | `type`: point, line, polygon, geometry, spatial_index | `raster` out of the first PR; `geometry` for mixed types |
| (none) | `multi`, `has_z`, `has_m` | §3: 55% of ArcGIS layers have Z or M |
| `srid` | `srid` or `crs` (AUTHORITY:CODE); `vertical_srid` or `vertical_crs` | §3: 9 non-EPSG CRSs, 42 vertical CRSs |
| `spatial_index` / `index` / `spatial_index` | `index: {system, resolution, encoding}` | `encoding`: hex string or 64-bit integer |
| `rollup_resolutions` / `hierarchy {parent, children}` | (derived from `system`, `resolution`) | |
| `geographic_level`, `geographic_hierarchy` / `geography.level`, `hierarchy` | dataset `geographic_level`; hierarchy from #21 | §6.4 |
| `spatial_join {predicate, from_column, to_column}` (#69) | relationship `spatial {from_field, to_field, predicate?, relate?, distance?, unit?}` | predicate optional (pramsey); `relate` for DE-9IM |
| (none) | `valid_time` with `end_inclusive`, `periods`, relationship `temporal` | §4.2; PODS: 71 of 73 tables have a valid-time pair |
| (none) | `cardinality: ManyToMany` | §2 |

## 8. Where we can help each other

| | CARTO | ArcGIS (us) |
|---|---|---|
| Brings | Warehouse-native agents on BigQuery, Snowflake, Databricks; spatial index practice (H3, Quadbin); an evaluation (about 50% fewer queries with a semantic model) | Breadth of the data model (Z/M, vertical CRS, domains, subtypes, linear referencing, relationship classes); a public reference writer and schemas (`github.com/mraad/layers-json`); validator rules; converters for File Geodatabase |
| Needs | Z/M and CRS cases from production GIS data; a temporal side for its spatial joins | Spatial indexes that warehouses use; the agent-side view of what a consumer needs first |
| Together | One pull request for asks 2 to 4, with both validators and example models from both sides. A joint ask to PostGIS (pramsey) for the §4.4 function semantics. |

## 9. What stays in the `ESRI` extension

Native field types when they are not the default for their data type (`SmallInteger`, `GUID`, …), the
display field, the subtype field, the feature class path, the precision grid (XY resolution and
tolerance), a service URL, topology and utility network rules. None of these holds geometry type,
CRS, time or spatial relations after this proposal. The token `ESRI` is not registered yet (ask 1).

## 10. Open questions

1. `Geography` as a data type, or `geodesic: true` on a `Geometry` descriptor?
2. Non-EPSG CRSs: an `AUTHORITY:CODE` string, PROJJSON (as GeoParquet uses), or out of scope?
3. Is `ManyToMany` required on a predicate relationship (our proposal), or implied by the predicate?
4. Where does the time zone of a `DateTime` field go: a key on `valid_time`, or a core key on the
   field for every model?
5. Named `periods` in the first pull request, or `valid_time` only?
6. Should the spec or only the validator state predicate legality by dimension?
7. Should a grid index declare its rollup parents, or is `system` + `resolution` enough?
8. Are two-dimensional predicates enough, or do pipeline and subsurface data need 3D distance?
9. Is `OSSIE_GEO` acceptable as the name of the shared profile extension? The `OSSIE_` prefix is the
   project's to give.
10. Is `end_inclusive` acceptable, or must an inclusive end date be a computed field?

## 11. Implementation and evidence

| What | Where | State |
|---|---|---|
| Reference writer and reader, `Geometry` descriptor, `valid_time`, predicate relationships | `github.com/mraad/layers-json` (`layers_json/ossie.py`, `layers_json/schemas/ossie-geo-schema.json`, `layers_json/schemas/geo-profile.schema.json`) | Public. 258 tests pass on Ossie `0.3.0.dev0`. |
| The schema delta | Our schema generator (not public) | Regenerated on Ossie `0.3.0.dev0`; adds `ManyToMany`. 31 tests pass. |
| Rules as ontology concepts; metrics; standalone mapping; half-open valid time; `end_inclusive` | Our rule engine (not public) | 232 tests pass on DuckDB and GEOS, and 21 on PostGIS. Ossie's `validate.py` passes the model, the ontology and the mapping. |
| Validation evidence | NorthSea model from `layers-json` | Ossie's `validate.py` passes it with the extended schema. The upstream schema refuses only the proposed keys: `Geometry`, `dimension.spatial`, `valid_time`, `spatial`, `temporal`, `ManyToMany`. |

We checked the valid-time rules in SQL, in `checks/`:

- `end_inclusive.sql` tests 28 pairs of periods and instants, and two instants in time. The output
  is the same on DuckDB 2.0.0 and on PostgreSQL 16.15 with PostGIS 3.6.4. Each row has the expected
  answer. PostgreSQL's own range operator `&&` agrees on all 28 pairs.
- `pods_valid_time.sql` runs on four PODS tables (62 rows) in both engines, with the same output.
  The start instant is valid, a null bound is open, and `end_inclusive` changes no answer, because
  PODS fills no end date. A spatial and temporal relationship gives the same pairs in both engines.
- A what-if in that file retires one pipe segment with a stored last day. At noon of that day, no
  segment is valid with an exclusive end, and one is valid with `end_inclusive`.

The reference writer implements a part of this proposal:

- **In the core delta:** `Geometry`, `dimension.spatial` with `type`, `multi` and `srid`,
  `valid_time` with `end_inclusive`, the `spatial` and `temporal` relationship blocks, and
  `ManyToMany`. Distance is in metres and duration is in seconds. Valid time is half-open in the
  rule engine. For `end_inclusive`, the engine moves the end one day on a `Date` field. On a
  `DateTime` field it moves the end to the next instant.
- **In the profile extension (`OSSIE_GEO`):** named `periods`, a dataset grid index (`h3`, `s2`,
  `geohash`), and field units, coded values and ranges.
- **In the `ESRI` extension:** our File Geodatabase converter carries `has_z`, `has_m` and a WKT
  CRS there today.
- **Proposed only:** `Geography`, `has_z` and `has_m` in core, `crs`, `vertical_srid` /
  `vertical_crs`, the field-level `index` with `encoding`, `from_period` / `to_period`, and the
  two `unit` keys.
- The writer takes `valid_time` from an overlay file. It does not read the time properties of the
  layer yet.

A spec pull request changes, together: `core-spec/spec.md`, `ossie-schema.json`, `spec.yaml`,
`python/src/ossie/models.py` (the SDK refuses unknown keys), `validation/validate.py`,
`docs/spec_changes.md`, an example, and the converters that must keep or ignore the new keys.

## 12. Steps

1. Done (2026-12-06): the short version is posted on #114 (`POST-114.md`). It invites CARTO to co-author.
2. Open the registry pull request: vendor `ESRI`, dialect `DUCKDB`, profile name `OSSIE_GEO`.
3. With CARTO: one spec pull request for §4.1 to §4.3.
4. With PostGIS: the §4.4 function set and mappings.
5. Ontology working group: the formula grammar and the reference geo ontology (§5).
6. Later: linear referencing (§6.2), weighted aggregation (§6.3), geographic levels with #21 (§6.4).
