# RecreationGov Layered Search — Multi-Vector Semantic Ranking

Semantic search over 5,531 U.S. campgrounds where **each row carries three independent embeddings** — *description*, *directions*, and *activities* — and results are ranked by a **weighted blend of those facets**. Tune the weights and you steer the ranking: hold the "vibe" steady while swapping "what I want to do," and the results re-rank accordingly. Entirely inside SQL Server 2025.

> Example intent: *"a quiet alpine lakeside vibe"* (description) **+** *"good for paddling"* (activities), filtered to **Colorado, reservable**. One query, two semantic axes, plus hard filters.

---

## The problem
A single embedding per row blurs different intents together. "What's the *vibe* of this place" and "what can I *do* there" are different questions — and "how do I get there" is a third. Collapsing them into one vector means you can't weight them independently. I wanted **per-facet** semantic search with controllable emphasis.

## What it does
- Stores **three separate `VECTOR(768)` columns** per campground (description / directions / activities).
- Ranks by a **weighted sum of per-field cosine distances**, so each facet's influence is a dial.
- Combines that semantic ranking with ordinary relational filters (state, reservable, stay limit, fees).

## The data
| | |
|---|---|
| `dbo.Campgrounds` | **5,531 rows** — Recreation.gov facilities that are campgrounds and have a description |
| Relational columns | Name, State, Latitude/Longitude, Reservable, StayLimit, FeeDesc |
| `DescriptionVec` | 5,531 embeddings (100% coverage) |
| `DirectionsVec` | 4,745 embeddings |
| `ActivitiesVec` | 4,607 embeddings |

*Source: Recreation.gov RIDB full CSV export — `ridb.recreation.gov/downloads/RIDBFullExport_V1_CSV.zip` (no API key). Activities are aggregated per facility from the RIDB `EntityActivities` feed.*

## Tech stack
- **SQL Server 2025** — native `VECTOR(768)` and `VECTOR_DISTANCE`
- **Brute-force cosine ranking** (no ANN index here — *by design*: you can't ANN-index a weighted sum of distances, and over 5.5k rows a full scan is instant)
- **In-database embeddings** via a local **Ollama** `nomic-embed-text` model registered as an external model
- **T-SQL** + a reusable **PowerShell** embedding loader (`embed_loader_generic.ps1`), run once per text column

## The layered query (the heart of it)
```sql
DECLARE @vibe     VECTOR(768) = AI_GENERATE_EMBEDDINGS(N'quiet alpine lakeside campground' USE MODEL OllamaNomic);
DECLARE @whatToDo VECTOR(768) = AI_GENERATE_EMBEDDINGS(N'kayaking and paddleboarding'      USE MODEL OllamaNomic);

SELECT TOP (20) Name, State, FeeDesc
FROM   dbo.Campgrounds
WHERE  State = 'CO' AND Reservable = 1
ORDER BY 0.6 * VECTOR_DISTANCE('cosine', DescriptionVec, @vibe)
       + 0.4 * VECTOR_DISTANCE('cosine', ActivitiesVec,  @whatToDo);
```
Swap the activity facet (e.g., hiking → water sports) and the ranking shifts while the "vibe" query stays fixed — verified behavior, in `campgrounds_layered_demos.sql`.

## Engineering challenges solved
- **Messy CSV.** The RIDB export has quoted, multi-line fields with embedded commas. `BULK INSERT ... WITH (FORMAT='CSV', FIELDQUOTE='"', ROWTERMINATOR='0x0a', CODEPAGE='65001')` parses it correctly, with `MAXERRORS` to skip a few malformed rows.
- **HTML in the text.** Descriptions and directions arrive as HTML. The loader strips tags and decodes entities *before* embedding (so the vectors are clean), while the stored column keeps the raw text for display.
- **Over-long descriptions.** A subset of descriptions exceed the embedding model's context and 400'd; capping length (a `-MaxChars` pass / `LEFT(...)`) got `DescriptionVec` to 100% coverage.
- **Join quirk.** Campground activities live under `EntityActivities.EntityType = 'Campground'` (not `'Facility'`); activity text is `STRING_AGG`'d per facility.

## Repo structure
| File | Purpose |
|---|---|
| `build_campgrounds_stage.sql` | Stage the raw RIDB CSVs |
| `build_campgrounds.sql` | Build the typed `Campgrounds` table (facility + address + activities) |
| `cleanup_recgov_html.sql` | Strip HTML from the stored text columns |
| `campgrounds_layered_demos.sql` | Layered multi-vector query examples |
| `embed_loader_generic.ps1` | Reusable PowerShell batch embedding loader (run per text column) |

## Reproduce (high level)
1. SQL Server 2025 with `VECTOR` features; Ollama running locally with `nomic-embed-text`.
2. Download + unzip the RIDB CSV export into a service-readable folder.
3. Run the SQL scripts in the order above; run the loader once per text column (`DescriptionVec`, `DirectionsVec`, `ActivitiesVec`).
4. Try the queries in `campgrounds_layered_demos.sql`.

*No credentials required — local SQL Server (Windows auth) and a local Ollama instance.*

---

*Part of my applied-AI portfolio — see [adam-sacks-portfolio](https://github.com/thesurfermonkey/adam-sacks-portfolio).*
