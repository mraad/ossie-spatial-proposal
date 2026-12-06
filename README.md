# Spatial semantics in Apache Ossie

A proposal to add spatial and temporal semantics to the [Apache Ossie](https://github.com/apache/ossie)
spec, from an ArcGIS view. It answers discussions
[#69](https://github.com/apache/ossie/discussions/69) and
[#114](https://github.com/apache/ossie/discussions/114).

| File | Contents |
|---|---|
| [SPATIAL-PROPOSAL.md](SPATIAL-PROPOSAL.md) | The full proposal: six asks, the measured ArcGIS data, the rules, the open questions and the evidence. |
| [POST-114.md](POST-114.md) | The short reply, [posted on #114](https://github.com/apache/ossie/discussions/114#discussioncomment-20183358) on 2026-12-06. |
| [index.html](index.html) | The one-page summary, served at https://mraad.github.io/ossie-spatial-proposal/ |
| [checks/](checks/) | SQL checks of the valid-time rules (§4.2) for DuckDB and PostgreSQL / PostGIS. Each file says how to run it. The PODS checks need a PODS file geodatabase. |

The reference writer is public: [layers-json](https://github.com/mraad/layers-json).

Comments are welcome on discussion #114.

License: [MIT](LICENSE).
