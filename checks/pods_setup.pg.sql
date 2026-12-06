-- PostGIS views over the PODS file geodatabase, read through ogr_fdw. Run inside a transaction and roll it back:
--   (echo 'BEGIN;'; cat pods_setup.pg.sql pods_valid_time.sql; echo 'ROLLBACK;') | psql -X -q --csv -t -d multi
-- g_m is the 2D geometry in UTM zone 14N (EPSG:32614), in metres.
CREATE SERVER pods_check FOREIGN DATA WRAPPER ogr_fdw
  OPTIONS (datasource '/gdb/PODS_FirstPipe_2026/Databases/PODS_FirstPipe_2026.gdb', format 'OpenFileGDB');
CREATE SCHEMA pods_check;
IMPORT FOREIGN SCHEMA ogr_all LIMIT TO (pipe_segment, valve, calibration_point, centerline) FROM SERVER pods_check INTO pods_check;
CREATE TEMP VIEW pipe_segment AS SELECT fid, from_date, to_date,
  ST_Transform(ST_SetSRID(ST_Force2D(shape), 4326), 32614) AS g_m FROM pods_check.pipe_segment;
CREATE TEMP VIEW valve AS SELECT fid, from_date, to_date,
  ST_Transform(ST_SetSRID(ST_Force2D(shape), 4326), 32614) AS g_m FROM pods_check.valve;
CREATE TEMP VIEW calibration_point AS SELECT fid, from_date, to_date,
  ST_Transform(ST_SetSRID(ST_Force2D(shape), 4326), 32614) AS g_m FROM pods_check.calibration_point;
CREATE TEMP VIEW centerline AS SELECT fid, from_date, to_date,
  ST_Transform(ST_SetSRID(ST_Force2D(shape), 4326), 32614) AS g_m FROM pods_check.centerline;
