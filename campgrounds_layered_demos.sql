USE RecreationGov;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON;
GO
IF EXISTS (SELECT 1 FROM sys.external_models WHERE name='OllamaNomic') DROP EXTERNAL MODEL OllamaNomic;
GO
CREATE EXTERNAL MODEL OllamaNomic AUTHORIZATION dbo
WITH (LOCATION='https://localhost:11443/api/embed', API_FORMAT='Ollama', MODEL_TYPE=EMBEDDINGS, MODEL='nomic-embed-text:latest');
GO
SELECT COUNT(*) AS total, COUNT(DescriptionVec) AS desc_vec, COUNT(DirectionsVec) AS dir_vec, COUNT(ActivitiesVec) AS act_vec FROM dbo.Campgrounds;
GO

/* LAYERED 1 — vibe (60%) + activities (40%), filtered to Colorado.
   Two separate semantic fields combined into one weighted score. */
DECLARE @qDesc VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: a quiet remote forest campground with shade, privacy, and a creek nearby' USE MODEL OllamaNomic) AS VECTOR(768));
DECLARE @qAct  VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: hiking, fishing, and wildlife viewing' USE MODEL OllamaNomic) AS VECTOR(768));
PRINT '=== L1: quiet forest vibe + hiking/fishing, Colorado ===';
SELECT TOP (8)
       CAST(0.6*VECTOR_DISTANCE('cosine',DescriptionVec,@qDesc) + 0.4*VECTOR_DISTANCE('cosine',ActivitiesVec,@qAct) AS decimal(9,4)) AS blended,
       Name, LEFT(ActivitiesText,42) AS activities
FROM dbo.Campgrounds
WHERE State='CO' AND DescriptionVec IS NOT NULL AND ActivitiesVec IS NOT NULL
ORDER BY blended;
GO

/* LAYERED 2 — SAME vibe query, but swap the activity facet to WATER sports.
   Demonstrates "layering": changing one facet changes the ranking. */
DECLARE @qDesc VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: a quiet remote forest campground with shade, privacy, and a creek nearby' USE MODEL OllamaNomic) AS VECTOR(768));
DECLARE @qWater VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: boating, paddling, kayaking, and swimming on a lake' USE MODEL OllamaNomic) AS VECTOR(768));
PRINT '=== L2: same vibe + WATER activities, Colorado (note different results) ===';
SELECT TOP (8)
       CAST(0.5*VECTOR_DISTANCE('cosine',DescriptionVec,@qDesc) + 0.5*VECTOR_DISTANCE('cosine',ActivitiesVec,@qWater) AS decimal(9,4)) AS blended,
       Name, LEFT(ActivitiesText,42) AS activities
FROM dbo.Campgrounds
WHERE State='CO' AND DescriptionVec IS NOT NULL AND ActivitiesVec IS NOT NULL
ORDER BY blended;
GO

/* LAYERED 3 — THREE facets: vibe (50%) + activities (30%) + access/directions (20%),
   reservable sites only, any state. */
DECLARE @qDesc VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: a family friendly campground by a lake with a sandy beach' USE MODEL OllamaNomic) AS VECTOR(768));
DECLARE @qAct  VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: swimming and boating' USE MODEL OllamaNomic) AS VECTOR(768));
DECLARE @qDir  VECTOR(768) = CAST(AI_GENERATE_EMBEDDINGS(N'search_query: easy paved road access close to a major highway' USE MODEL OllamaNomic) AS VECTOR(768));
PRINT '=== L3: family lake vibe + swim/boat + easy access, reservable only ===';
SELECT TOP (8)
       CAST(0.5*VECTOR_DISTANCE('cosine',DescriptionVec,@qDesc) + 0.3*VECTOR_DISTANCE('cosine',ActivitiesVec,@qAct) + 0.2*VECTOR_DISTANCE('cosine',DirectionsVec,@qDir) AS decimal(9,4)) AS blended,
       Name, State, LEFT(Description,38) AS vibe
FROM dbo.Campgrounds
WHERE Reservable=1 AND DescriptionVec IS NOT NULL AND ActivitiesVec IS NOT NULL AND DirectionsVec IS NOT NULL
ORDER BY blended;
GO
