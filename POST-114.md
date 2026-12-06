# Reply on apache/ossie discussion #114

Posted on 2026-12-06: https://github.com/apache/ossie/discussions/114#discussioncomment-20183358
The full text is [SPATIAL-PROPOSAL.md](SPATIAL-PROPOSAL.md).

---

Hi @xavipereztr, @anamanvil, thanks for opening this and for registering `CARTO`. We carry the same
facts from ArcGIS in an `ESRI` extension today, and we would like to co-author one core proposal
with you.

**Why core.** `extensions/vendors.md` says that metadata more than one vendor needs belongs in the
spec. Two vendors now carry geometry type, CRS and spatial joins in two payloads, and a third asked
for a common form here in August. Also, in `0.3.0.dev0` an absent `cardinality` means `ManyToOne`,
so a spatial join cannot be written correctly. And `OSSIE_SQL_2026` has no spatial functions, so every
spatial metric is a non-portable dialect that a consumer may ignore.

**What ArcGIS data adds to the minimal core.** We scanned 47 file geodatabases (202 feature classes)
and a PODS pipeline database:

- 55% of the feature classes have Z or M values. `type` + `srid` cannot say so.
- 42 have a vertical CRS (PODS: NAVD88 height in US survey feet), and 9 use a CRS with no EPSG code.
- 53% are multipart.

**One shape.** The schema block in this post, example 2 and the blog use three variants. We propose:

```yaml
dimension:
  spatial:
    type: point            # point | line | polygon | geometry | spatial_index
    multi: false
    has_z: true
    has_m: true
    srid: 4326             # or crs: "ESRI:102039" for a CRS with no EPSG code
    vertical_srid: 6360    # optional; or vertical_crs: "ESRI:105703"
    # spatial_index: index: {system: h3, resolution: 8, encoding: hex | uint64}
```

with data types `Geometry` and `Geography`, and on relationships:

```yaml
- name: wells_near_pipelines
  from: Wells
  to: Pipelines
  cardinality: ManyToMany                  # new value
  spatial: {from_field: geometry, to_field: geometry, predicate: within_distance, distance: 500, unit: m}
```

The predicate is optional, as @pramsey suggested on #69: `spatial: {from_field, to_field}` alone
declares a potential join. A DE-9IM `relate` pattern can replace a named predicate. A dataset can
also declare `valid_time`, so that a relationship can add `temporal: {predicate: during}`. In PODS,
71 of 73 tables carry a `from_date` / `to_date` pair. We propose a half-open period,
`[start, end)`, as in SQL:2011, with an optional `end_inclusive: true` for data that stores the last
valid day.

**Evidence.** A public writer and the schema delta are in
[mraad/layers-json](https://github.com/mraad/layers-json) (`layers_json/ossie.py`,
`layers_json/schemas/ossie-geo-schema.json`). It implements `type`, `multi`, `srid`, `valid_time`
with `end_inclusive`, the two relationship blocks and `ManyToMany`. `has_z`, `has_m` and the vertical CRS are proposed
only. Ossie's `validate.py` passes our NorthSea model with the extended schema. The upstream schema
refuses only the proposed keys.

A one-page summary of the full proposal: https://claude.ai/artifact/N9yYTNnGJzpa4qQPdgTqjb

**Proposed steps.**

1. A small registry PR: vendor `ESRI`, dialect `DUCKDB`, and the shared profile name `OSSIE_GEO`.
2. A joint PR for the descriptor, `valid_time` and predicate relationships, with example models from
   both sides.
3. With the PostGIS folks: a recommended `ST_*` set for `OSSIE_SQL_2026`.
4. Separately, with the ontology group: a defined grammar for `derived_by`, so that rules can use
   spatial predicates.

Spatial indexes beyond `{system, resolution, encoding}`, hierarchies (with #21) and weighted
aggregation can follow, as you suggested. Would you like to start on step 2 together?
