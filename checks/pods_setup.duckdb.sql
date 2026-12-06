-- DuckDB views over the PODS file geodatabase. Replace __PODS_GDB__ with the path of PODS_FirstPipe_2026.gdb.
-- g_m is the 2D geometry in UTM zone 14N (EPSG:32614), in metres.
LOAD spatial;
CREATE TEMP VIEW pipe_segment AS SELECT objectid AS fid, from_date, to_date,
  ST_Transform(ST_Force2D(shape), 'EPSG:4326', 'EPSG:32614', always_xy := true) AS g_m FROM st_read('__PODS_GDB__', layer = 'PIPE_SEGMENT');
CREATE TEMP VIEW valve AS SELECT objectid AS fid, from_date, to_date,
  ST_Transform(ST_Force2D(shape), 'EPSG:4326', 'EPSG:32614', always_xy := true) AS g_m FROM st_read('__PODS_GDB__', layer = 'VALVE');
CREATE TEMP VIEW calibration_point AS SELECT objectid AS fid, from_date, to_date,
  ST_Transform(ST_Force2D(shape), 'EPSG:4326', 'EPSG:32614', always_xy := true) AS g_m FROM st_read('__PODS_GDB__', layer = 'CALIBRATION_POINT');
CREATE TEMP VIEW centerline AS SELECT objectid AS fid, from_date, to_date,
  ST_Transform(ST_Force2D(shape), 'EPSG:4326', 'EPSG:32614', always_xy := true) AS g_m FROM st_read('__PODS_GDB__', layer = 'CENTERLINE');
