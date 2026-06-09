USE RecreationGov;
SET NOCOUNT ON;
GO
DROP TABLE IF EXISTS dbo.FacilitiesStg;
CREATE TABLE dbo.FacilitiesStg (
    FacilityID nvarchar(20), LegacyFacilityID nvarchar(20), OrgFacilityID nvarchar(60), ParentOrgID nvarchar(20), ParentRecAreaID nvarchar(20),
    FacilityName nvarchar(300), FacilityDescription nvarchar(max), FacilityTypeDescription nvarchar(60), FacilityUseFeeDescription nvarchar(max),
    FacilityDirections nvarchar(max), FacilityPhone nvarchar(60), FacilityEmail nvarchar(160), FacilityReservationURL nvarchar(600), FacilityMapURL nvarchar(600),
    FacilityAdaAccess nvarchar(60), FacilityAccessibilityText nvarchar(max), FacilityLongitude nvarchar(30), FacilityLatitude nvarchar(30),
    Keywords nvarchar(max), StayLimit nvarchar(120), Reservable nvarchar(10), Enabled nvarchar(10), LastUpdatedDate nvarchar(40)
);
GO
BULK INSERT dbo.FacilitiesStg
FROM 'C:\ProgramData\RecGov_Data\Facilities_API_v1.csv'
WITH (FORMAT='CSV', FIELDQUOTE='"', FIRSTROW=2, ROWTERMINATOR='0x0a', CODEPAGE='65001', TABLOCK, MAXERRORS=1000);
SELECT COUNT(*) AS staged_facilities FROM dbo.FacilitiesStg;
GO
SELECT TOP (12) FacilityTypeDescription, COUNT(*) AS n FROM dbo.FacilitiesStg GROUP BY FacilityTypeDescription ORDER BY n DESC;
SELECT COUNT(*) AS campgrounds_with_desc
FROM dbo.FacilitiesStg
WHERE FacilityTypeDescription='Campground' AND FacilityDescription IS NOT NULL AND LEN(FacilityDescription) > 0;
GO
