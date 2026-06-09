USE RecreationGov;
SET NOCOUNT ON;
GO
DECLARE @i int = 0;
WHILE @i < 400 AND EXISTS (SELECT 1 FROM dbo.Campgrounds WHERE Description LIKE '%<%>%')
BEGIN
    UPDATE dbo.Campgrounds
    SET Description = STUFF(Description, PATINDEX('%<%>%', Description),
            CHARINDEX('>', Description, PATINDEX('%<%>%', Description)) - PATINDEX('%<%>%', Description) + 1, ' ')
    WHERE Description LIKE '%<%>%';
    SET @i += 1;
END
SET @i = 0;
WHILE @i < 400 AND EXISTS (SELECT 1 FROM dbo.Campgrounds WHERE Directions LIKE '%<%>%')
BEGIN
    UPDATE dbo.Campgrounds
    SET Directions = STUFF(Directions, PATINDEX('%<%>%', Directions),
            CHARINDEX('>', Directions, PATINDEX('%<%>%', Directions)) - PATINDEX('%<%>%', Directions) + 1, ' ')
    WHERE Directions LIKE '%<%>%';
    SET @i += 1;
END
-- decode common HTML entities
UPDATE dbo.Campgrounds SET Description = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(Description,'&nbsp;',' '),'&amp;','&'),'&lt;','<'),'&gt;','>'),'&#39;','''') WHERE Description LIKE '%&%;%';
UPDATE dbo.Campgrounds SET Directions  = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(Directions ,'&nbsp;',' '),'&amp;','&'),'&lt;','<'),'&gt;','>'),'&#39;','''') WHERE Directions  LIKE '%&%;%';
-- collapse repeated spaces, trim
DECLARE @j int = 0;
WHILE @j < 6 BEGIN
    UPDATE dbo.Campgrounds SET Description = REPLACE(Description,'  ',' ') WHERE Description LIKE '%  %';
    UPDATE dbo.Campgrounds SET Directions  = REPLACE(Directions ,'  ',' ') WHERE Directions  LIKE '%  %';
    SET @j += 1;
END
UPDATE dbo.Campgrounds SET Description = LTRIM(RTRIM(Description)), Directions = LTRIM(RTRIM(Directions));
GO
SELECT TOP (4) Name, State, LEFT(Description,90) AS descr FROM dbo.Campgrounds WHERE State='CO' ORDER BY Name;
GO
