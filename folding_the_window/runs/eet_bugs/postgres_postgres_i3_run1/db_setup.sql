create table t0 ( 
vkey int4 ,
pkey int4 ,
c0 timestamp ,
c1 timestamp ,
c2 timestamp ,
c3 numeric ,
c4 text 
,
primary key(vkey)
);
create table t1 ( 
vkey int4 ,
pkey int4 ,
c5 int4 ,
c6 numeric ,
c7 int4 ,
c8 int4 ,
c9 int4 ,
c10 timestamp ,
c11 int4 ,
c12 timestamp ,
c13 text 
,
primary key(c5)
);
create table t2 ( 
vkey int4 ,
pkey int4 ,
c14 timestamp ,
c15 numeric ,
c16 timestamp ,
c17 int4 ,
c18 text ,
c19 text ,
c20 text ,
c21 timestamp 
,
primary key(vkey)
);
create view t3 as 
select  
    ref_0.vkey as c_0, 
    pg_catalog.stddev_pop(ref_0.pkey) as c_1, 
    pg_catalog.max(ref_0.c10) as c_2, 
    pg_catalog.sum((select pg_catalog.min(t2.c15) from t2)
        ) as c_3, 
    pg_catalog.min(pg_catalog.timestamp_smaller(ref_0.c10,
        ref_0.c12)) as c_4
  from 
    t1 as ref_0
  where ((((ref_0.pkey) between (pg_catalog.ascii((select c4 from t0 order by t0.c4 limit 1 offset 1)
              )) and (pg_catalog.textlen((select pg_catalog.max(t0.c4) from t0)
              ))) 
        or ((pg_catalog.regexp_like(ref_0.c13,
            (select pg_catalog.max(t0.c4) from t0)
              )) in (select distinct 
                true::bool as c_0
              from 
                t1 as ref_1
              where false::bool
            except
            select distinct 
                (((ref_2.c6) <> (ref_0.c6)) 
                    and (null::bool)) 
                  or (null::bool) as c_0
              from 
                t1 as ref_2
              where (ref_2.pkey) >= ( 
                select  
                    ref_2.c8 as c_0
                  from 
                    t2 as ref_3
                  where false::bool
                  order by c_0 asc
                   limit 1)))) 
      and (true::bool)) 
    and (((select vkey from t2 order by t2.vkey limit 1 offset 2)
        ) >= ((select vkey from t0 order by t0.vkey limit 1 offset 22)
        ))
  group by ref_0.vkey having (pg_catalog.stddev_pop(ref_0.pkey)) in (select  
            67.5 as c_0
          from 
            (t2 as ref_9
              left outer join t0 as ref_10
              on (ref_9.c20 = ref_10.c4 ))
          where (pg_catalog.min(ref_0.c12)) <> (ref_10.c1)
        union all
        select  
            pg_catalog.var_pop(ref_0.c11) as c_0
          from 
            (t1 as ref_11
              cross join t1 as ref_12
              )
          where ((pg_catalog.var_pop(ref_0.pkey)) <= (pg_catalog.stddev_samp(ref_0.c5))) 
            and ((null::bool) 
              and (((true::bool) 
                  and ((null::bool) 
                    or (not (not ((pg_catalog.min(ref_0.c13)) like 'V%_'))))) 
                or ((pg_catalog.var_samp(ref_0.c5)) <= (pg_catalog.variance(ref_0.c9))))));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(1, 11000, make_timestamp(1993, 5, 2, 20, 4, 9), make_timestamp(2084, 6, 12, 3, 12, 11), make_timestamp(2076, 2, 17, 6, 44, 19), -0.0, 'O<E');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(2, 12000, make_timestamp(2050, 2, 12, 21, 36, 56), 97.11, make_timestamp(1973, 4, 28, 12, 58, 8), 7, '/#', null::text, '6,9B', make_timestamp(2012, 7, 28, 17, 56, 6));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(3, 13000, make_timestamp(2083, 4, 26, 22, 34, 45), -46.76, make_timestamp(2084, 10, 10, 10, 26, 11), 25, '6.', ',', 'Kkpz', make_timestamp(2087, 11, 20, 19, 55, 7));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(4, 14000, null::timestamp, -72.15, make_timestamp(1975, 6, 21, 23, 49, 27), -57, '', 'z', 'Vh$=$', make_timestamp(1979, 6, 3, 23, 55, 10));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(5, 15000, 45, 0.0, 52, -26, 0, null::timestamp, -84, make_timestamp(1987, 7, 9, 20, 17, 32), '?2d,l');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(7, 17000, make_timestamp(2087, 9, 8, 23, 55, 38), -42.46, make_timestamp(1995, 2, 10, 5, 32, 48), -27, '>i', '}?1~*', 'H}', make_timestamp(2092, 10, 12, 4, 24, 14));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(8, 18000, make_timestamp(2002, 2, 5, 21, 45, 48), -51.89, make_timestamp(2077, 3, 10, 5, 35, 8), 0, '1', '', null::text, null::timestamp);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(9, 19000, make_timestamp(2098, 1, 16, 12, 24, 31), make_timestamp(2078, 8, 12, 7, 31, 21), make_timestamp(2080, 1, 3, 22, 25, 44), 0.0, '+A');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(10, 20000, make_timestamp(1970, 7, 13, 5, 54, 12), make_timestamp(2015, 5, 1, 4, 18, 19), make_timestamp(2066, 5, 27, 10, 22, 28), -90.34, '!8&A');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(11, 21000, make_timestamp(2105, 8, 12, 6, 59, 20), make_timestamp(2064, 7, 7, 23, 15, 25), make_timestamp(2092, 12, 1, 3, 18, 54), -66.36, '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(12, 22000, make_timestamp(2003, 10, 7, 13, 34, 54), make_timestamp(1976, 10, 21, 22, 1, 52), make_timestamp(2022, 6, 28, 7, 9, 47), -7.17, null::text);
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(13, 23000, make_timestamp(2006, 8, 26, 7, 5, 22), -0.0, make_timestamp(2004, 2, 5, 7, 0, 25), -27, 'NUQEa', '358', 'SY>', make_timestamp(2062, 9, 27, 3, 25, 45));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(14, 24000, make_timestamp(2066, 11, 4, 13, 51, 56), make_timestamp(2104, 12, 26, 13, 8, 36), make_timestamp(2035, 12, 6, 19, 19, 42), null::numeric, 'AW!');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(16, 26000, -2, 0.0, null::int4, -34, -14, make_timestamp(2077, 5, 18, 10, 34, 32), -92, make_timestamp(2005, 5, 18, 13, 4, 17), '=Pr');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(17, 27000, make_timestamp(1995, 7, 3, 16, 47, 9), 0.0, make_timestamp(2042, 5, 24, 3, 38, 15), -42, 'Y>8', '^', '*j4&$', make_timestamp(2022, 12, 10, 20, 13, 57));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(18, 28000, make_timestamp(2090, 6, 6, 7, 24, 18), make_timestamp(1974, 11, 15, 15, 8, 52), make_timestamp(2094, 3, 10, 9, 42, 24), -48.13, 'Z<');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(20, 30000, 84, -95.57, 24, 17, -88, make_timestamp(2014, 10, 24, 20, 39, 15), 0, make_timestamp(2008, 3, 7, 3, 35, 14), '(s[y');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(21, 31000, -20, -0.0, 53, 18, -15, make_timestamp(1975, 8, 19, 17, 14, 0), 0, make_timestamp(1989, 1, 16, 4, 44, 36), ';lI ;');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(22, 32000, 35, null::numeric, 24, -86, -41, make_timestamp(2023, 8, 9, 0, 44, 5), 0, make_timestamp(2067, 9, 9, 4, 30, 39), '<');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(23, 33000, make_timestamp(1980, 3, 17, 6, 18, 38), make_timestamp(1972, 5, 6, 2, 17, 1), make_timestamp(2071, 4, 16, 10, 51, 38), 75.28, 'Txy');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(24, 34000, make_timestamp(2007, 11, 8, 12, 15, 6), -0.0, make_timestamp(2051, 7, 14, 18, 39, 21), -58, ')o', '.A7zH', '9,', make_timestamp(2005, 2, 28, 4, 20, 9));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(25, 35000, make_timestamp(2082, 12, 5, 12, 32, 30), null::numeric, make_timestamp(1983, 10, 24, 19, 56, 30), 0, '?e', '', '', null::timestamp);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(26, 36000, make_timestamp(2053, 12, 20, 16, 35, 24), make_timestamp(2089, 1, 5, 7, 1, 56), make_timestamp(2079, 7, 8, 2, 42, 4), 55.78, 'D~');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(27, 37000, -0, -19.99, -0, 19, 0, make_timestamp(2028, 9, 7, 1, 10, 41), 20, null::timestamp, 'H');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(28, 38000, make_timestamp(2001, 5, 11, 22, 24, 9), make_timestamp(1976, 7, 18, 16, 53, 35), null::timestamp, -6.18, '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(29, 39000, make_timestamp(2050, 12, 12, 10, 38, 36), null::timestamp, make_timestamp(2002, 1, 25, 11, 36, 28), 26.94, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(30, 40000, make_timestamp(2055, 7, 21, 20, 53, 27), make_timestamp(1972, 12, 26, 5, 6, 58), make_timestamp(2073, 2, 12, 9, 34, 4), -46.16, '#oX');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(31, 41000, make_timestamp(2072, 10, 13, 11, 2, 36), make_timestamp(2037, 9, 24, 10, 22, 48), make_timestamp(1991, 4, 11, 5, 13, 58), 6.5, 'r5?');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(32, 42000, 3, -3.53, null::int4, null::int4, -0, make_timestamp(2083, 10, 28, 19, 58, 36), -0, make_timestamp(2059, 8, 28, 13, 59, 4), 'P$eN');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(33, 43000, -25, -21.49, -0, null::int4, -88, make_timestamp(2031, 5, 28, 9, 14, 52), null::int4, null::timestamp, '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(34, 44000, make_timestamp(1976, 12, 5, 16, 4, 34), make_timestamp(2083, 11, 13, 3, 58, 3), make_timestamp(2101, 3, 19, 23, 49, 19), -0.0, 'm>}');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(35, 45000, make_timestamp(2086, 8, 5, 6, 12, 26), 10.8, make_timestamp(1995, 7, 4, 0, 11, 53), 0, 'o(', '', '3-2Y9', make_timestamp(2090, 6, 6, 17, 44, 4));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(36, 46000, 86, null::numeric, -0, 0, -37, make_timestamp(2038, 10, 21, 21, 22, 51), -27, make_timestamp(1970, 11, 15, 16, 17, 20), ']L8');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(37, 47000, make_timestamp(2078, 12, 2, 0, 27, 30), null::timestamp, make_timestamp(2008, 5, 25, 6, 25, 28), -97.61, '.Q,:');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(38, 48000, make_timestamp(2043, 1, 22, 20, 56, 12), make_timestamp(2013, 1, 1, 11, 26, 15), make_timestamp(2046, 2, 19, 9, 5, 47), -25.78, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(39, 49000, make_timestamp(2005, 10, 17, 19, 0, 41), make_timestamp(2041, 4, 1, 16, 24, 6), make_timestamp(2086, 3, 12, 6, 16, 32), -44.31, 'UE');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(40, 50000, make_timestamp(2074, 5, 23, 3, 39, 55), 0.0, make_timestamp(2064, 10, 20, 22, 4, 42), -87, '3MLS', '+V213', 'hfo', make_timestamp(2024, 4, 6, 18, 55, 20));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(42, 52000, null::timestamp, -67.90, make_timestamp(2052, 1, 20, 16, 27, 26), 31, null::text, 'e`Aa.', '', make_timestamp(2079, 8, 20, 16, 58, 5));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(44, 54000, null::timestamp, null::timestamp, make_timestamp(2065, 12, 27, 22, 36, 51), -63.10, '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(45, 55000, null::timestamp, make_timestamp(1982, 1, 10, 12, 14, 51), null::timestamp, -0.0, 'YMfE');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(46, 56000, -5, 55.35, 0, -10, -21, make_timestamp(2043, 5, 9, 18, 17, 46), -47, null::timestamp, 'c0w&');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(47, 57000, make_timestamp(2054, 7, 3, 14, 17, 42), make_timestamp(2031, 3, 5, 0, 59, 49), make_timestamp(2000, 2, 7, 22, 40, 33), 33.36, 'iWX<C');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(48, 58000, make_timestamp(2095, 3, 13, 7, 13, 53), -100.71, make_timestamp(2028, 12, 9, 17, 21, 27), -8, 'Om>0]', 'utA', '', make_timestamp(2022, 6, 15, 5, 52, 25));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(52, 62000, make_timestamp(2072, 6, 19, 1, 17, 0), make_timestamp(2100, 11, 4, 9, 26, 25), make_timestamp(2054, 1, 4, 0, 8, 58), -6.87, 'XS');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(53, 63000, null::timestamp, make_timestamp(2056, 2, 24, 0, 23, 23), null::timestamp, 96.45, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(54, 64000, make_timestamp(2011, 2, 11, 1, 1, 11), make_timestamp(2000, 5, 12, 20, 54, 39), make_timestamp(2039, 7, 28, 6, 6, 14), -30.66, '2w:');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(55, 65000, make_timestamp(2005, 5, 18, 23, 58, 33), make_timestamp(1981, 4, 11, 9, 27, 59), make_timestamp(2087, 3, 27, 15, 6, 27), -0.0, 's*GP');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(57, 67000, -12, 33.67, null::int4, -0, 34, make_timestamp(1991, 10, 11, 2, 13, 36), -72, make_timestamp(2044, 7, 10, 8, 12, 23), '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(58, 68000, make_timestamp(2002, 12, 6, 13, 15, 33), make_timestamp(2079, 12, 6, 21, 25, 15), make_timestamp(2088, 5, 6, 16, 42, 28), 0.0, ')n*7U');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(60, 70000, null::timestamp, make_timestamp(2000, 10, 23, 5, 36, 21), make_timestamp(2024, 9, 14, 8, 20, 38), 49.93, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(61, 71000, make_timestamp(2087, 1, 21, 5, 50, 9), make_timestamp(2079, 5, 13, 2, 26, 36), make_timestamp(1973, 1, 7, 8, 23, 51), 76.57, '?J|EO');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(62, 72000, make_timestamp(2099, 7, 26, 13, 20, 44), null::timestamp, make_timestamp(2025, 12, 2, 6, 34, 58), 0.0, '4l');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(63, 73000, make_timestamp(1995, 11, 28, 4, 6, 8), make_timestamp(1981, 8, 27, 12, 30, 34), make_timestamp(2095, 10, 23, 7, 57, 0), -59.23, 'u52q');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(65, 75000, make_timestamp(2037, 12, 20, 19, 47, 51), make_timestamp(1980, 9, 2, 23, 35, 38), make_timestamp(2048, 8, 6, 1, 23, 39), -84.28, 'fm');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(66, 76000, null::timestamp, 35.92, make_timestamp(2004, 1, 7, 18, 32, 52), -0, null::text, 'Ed:j', 'J#.[', make_timestamp(2039, 4, 22, 11, 13, 29));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(67, 77000, make_timestamp(2089, 5, 13, 22, 0, 42), make_timestamp(2101, 9, 14, 10, 23, 47), make_timestamp(2083, 6, 14, 8, 1, 17), -14.91, '');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(68, 78000, make_timestamp(2073, 11, 24, 4, 41, 39), -0.0, null::timestamp, -92, null::text, '', null::text, null::timestamp);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(69, 79000, null::timestamp, make_timestamp(2072, 10, 9, 15, 24, 0), make_timestamp(1992, 2, 22, 21, 31, 2), null::numeric, 'q');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(71, 81000, null::timestamp, 32.8, make_timestamp(2049, 12, 3, 4, 12, 23), 33, 'D', '', '^9CHK', make_timestamp(2028, 2, 16, 8, 27, 12));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(72, 82000, make_timestamp(1990, 12, 5, 15, 15, 3), -71.18, null::timestamp, -0, 'RQPx@', 'Xo9K', null::text, make_timestamp(2065, 1, 22, 10, 19, 16));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(74, 84000, 44, -42.70, -79, 26, -43, make_timestamp(2094, 9, 12, 15, 52, 19), 0, make_timestamp(2055, 6, 7, 23, 50, 55), ')g');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(75, 85000, -94, 0.0, -0, 67, 21, make_timestamp(1987, 3, 17, 17, 17, 49), 0, make_timestamp(2067, 11, 23, 3, 26, 57), '');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(76, 86000, 52, 21.12, -17, 61, 50, make_timestamp(2017, 4, 18, 18, 50, 3), -15, make_timestamp(2068, 1, 7, 2, 53, 37), '?s`)');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(77, 87000, make_timestamp(2020, 5, 26, 14, 3, 52), -0.0, make_timestamp(1991, 12, 17, 23, 41, 41), -3, null::text, 'pKGg', 'GtQ', make_timestamp(2094, 8, 25, 11, 37, 42));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(78, 88000, make_timestamp(1973, 8, 22, 0, 50, 55), make_timestamp(2062, 9, 20, 9, 8, 31), make_timestamp(2105, 9, 22, 16, 11, 37), -0.0, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(79, 89000, null::timestamp, make_timestamp(2010, 3, 5, 23, 5, 13), make_timestamp(2006, 9, 9, 10, 13, 5), 53.63, '.');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(80, 90000, make_timestamp(2001, 5, 12, 22, 15, 6), make_timestamp(2074, 1, 1, 20, 28, 12), make_timestamp(2080, 11, 8, 14, 36, 34), -100.83, ')a=g');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(81, 91000, make_timestamp(2031, 8, 16, 22, 54, 19), -0.0, make_timestamp(2096, 8, 13, 9, 59, 15), 37, '#', '<vWW', '(5U', make_timestamp(2085, 11, 11, 10, 48, 12));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(82, 92000, make_timestamp(2049, 9, 5, 18, 30, 13), 0.0, null::timestamp, 2, ',', 'JtO)u', 'o)4', make_timestamp(2012, 3, 17, 13, 46, 15));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(83, 93000, make_timestamp(2022, 4, 27, 0, 21, 1), make_timestamp(2087, 7, 27, 10, 29, 56), make_timestamp(1997, 9, 2, 13, 38, 30), -16.35, 'L]');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(84, 94000, null::timestamp, 5.43, make_timestamp(1987, 6, 5, 3, 37, 27), -46, '#DPol', 'r+N', ']<', make_timestamp(2050, 12, 6, 13, 59, 28));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(86, 96000, make_timestamp(2022, 6, 3, 10, 40, 35), 37.44, null::timestamp, null::int4, '`HsPM', '', '}.', make_timestamp(2080, 10, 11, 2, 52, 30));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(87, 97000, make_timestamp(2060, 7, 20, 21, 26, 31), make_timestamp(2069, 1, 23, 3, 16, 28), make_timestamp(2004, 10, 20, 5, 29, 52), -0.0, null::text);
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(88, 98000, -4, -67.86, -71, 69, -73, make_timestamp(2003, 11, 16, 9, 53, 42), -0, make_timestamp(2100, 4, 12, 10, 47, 17), 'qmn');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(89, 99000, make_timestamp(2095, 12, 25, 10, 44, 26), make_timestamp(2094, 7, 9, 8, 26, 21), make_timestamp(2084, 6, 1, 14, 12, 51), -9.26, '6zl.');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(92, 102000, make_timestamp(2046, 1, 1, 11, 22, 41), -0.0, make_timestamp(2094, 3, 5, 8, 37, 43), 62, 'g', ':&Z', 'gV', make_timestamp(2095, 7, 2, 15, 56, 13));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(93, 103000, -28, 39.44, 89, 69, -42, make_timestamp(1992, 4, 28, 2, 47, 7), 22, make_timestamp(2096, 5, 1, 15, 1, 47), 'v1CO)');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(94, 104000, make_timestamp(2070, 8, 15, 3, 41, 20), make_timestamp(2002, 8, 26, 0, 53, 23), null::timestamp, -100.61, 'a');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(95, 105000, make_timestamp(2000, 10, 4, 12, 56, 30), null::numeric, null::timestamp, -74, 'Unv/', 'IW', null::text, make_timestamp(2043, 6, 15, 14, 23, 26));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(96, 106000, -84, 74.57, -94, -0, 40, make_timestamp(2082, 6, 25, 21, 8, 17), -21, make_timestamp(2081, 4, 27, 15, 11, 16), '9!D');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(97, 107000, make_timestamp(2030, 12, 17, 21, 11, 27), -0.0, make_timestamp(2034, 11, 17, 12, 29, 44), 84, null::text, '.8', '8Y|i', make_timestamp(2008, 3, 13, 15, 38, 16));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(98, 108000, -61, -59.65, -35, -0, 40, make_timestamp(2062, 6, 25, 14, 40, 42), -0, make_timestamp(2054, 1, 26, 13, 40, 51), 'H');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(99, 109000, make_timestamp(2090, 11, 14, 15, 53, 4), make_timestamp(2104, 7, 2, 1, 26, 23), make_timestamp(2007, 1, 24, 15, 32, 1), -73.15, 'j');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(100, 110000, make_timestamp(1970, 4, 15, 6, 48, 54), make_timestamp(2048, 3, 11, 16, 32, 12), make_timestamp(2097, 1, 15, 0, 24, 1), -3.57, '*q6');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(101, 111000, make_timestamp(2002, 8, 23, 20, 38, 14), null::timestamp, make_timestamp(1989, 4, 2, 2, 44, 11), 0.0, '!)');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(103, 113000, make_timestamp(2080, 6, 26, 12, 49, 58), null::numeric, null::timestamp, -34, 'j=L', '(F{,.', 'p', null::timestamp);
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(104, 114000, -56, 42.8, 17, 78, -0, make_timestamp(2090, 3, 16, 12, 26, 35), -0, make_timestamp(2095, 10, 18, 8, 33, 17), '');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(105, 115000, make_timestamp(1977, 1, 18, 5, 3, 41), -0.0, make_timestamp(2058, 3, 1, 19, 54, 31), 0, null::text, 'D=P Z', '(', make_timestamp(2013, 3, 6, 2, 3, 15));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(106, 116000, make_timestamp(2034, 2, 3, 3, 53, 31), make_timestamp(2097, 1, 27, 17, 44, 35), make_timestamp(2027, 7, 26, 6, 54, 34), null::numeric, 'L<Ov');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(107, 117000, make_timestamp(2003, 12, 20, 9, 37, 10), make_timestamp(2053, 10, 27, 1, 41, 11), make_timestamp(2060, 11, 28, 12, 15, 7), 38.59, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(108, 118000, make_timestamp(2053, 8, 25, 22, 2, 1), make_timestamp(2035, 3, 10, 13, 13, 25), make_timestamp(2070, 3, 18, 5, 42, 55), 0.0, 'QMLJ');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(113, 123000, make_timestamp(1990, 3, 2, 7, 35, 9), -0.0, make_timestamp(1977, 8, 14, 19, 55, 52), -0, 'p[CU', 'ORIaV', 'l', make_timestamp(2001, 11, 1, 9, 56, 1));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(114, 124000, make_timestamp(2034, 7, 7, 4, 57, 45), make_timestamp(2062, 12, 10, 13, 38, 51), make_timestamp(2028, 6, 18, 5, 35, 35), -42.50, 'uX~');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(115, 125000, make_timestamp(2099, 5, 2, 6, 3, 20), make_timestamp(2043, 9, 28, 17, 17, 28), make_timestamp(2096, 3, 4, 7, 31, 35), -0.0, 'g$755');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(116, 126000, make_timestamp(2084, 11, 15, 4, 44, 23), make_timestamp(2007, 11, 9, 19, 2, 50), make_timestamp(2045, 4, 22, 20, 2, 47), -65.41, '');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(117, 127000, make_timestamp(1984, 12, 22, 13, 58, 46), make_timestamp(1988, 4, 2, 2, 25, 33), null::timestamp, null::numeric, 'Zk');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(118, 128000, 75, -80.76, -86, 35, 26, make_timestamp(2028, 10, 4, 1, 52, 53), -82, make_timestamp(1982, 5, 16, 10, 19, 0), '');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(119, 129000, make_timestamp(1998, 5, 16, 16, 22, 21), null::numeric, make_timestamp(1985, 11, 20, 9, 34, 17), 0, '.B6', '', 'x', make_timestamp(2023, 5, 2, 19, 57, 4));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(120, 130000, make_timestamp(2027, 8, 14, 8, 30, 44), 29.83, make_timestamp(1976, 12, 16, 4, 21, 48), -96, 'u', 'UkT', '5(', make_timestamp(2014, 3, 2, 21, 45, 31));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(122, 132000, make_timestamp(1995, 1, 27, 10, 0, 13), make_timestamp(1993, 11, 15, 12, 4, 0), make_timestamp(1989, 11, 4, 17, 56, 39), 81.65, 'zZ<');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(123, 133000, make_timestamp(2106, 8, 5, 4, 57, 32), 0.0, make_timestamp(2021, 5, 4, 15, 47, 34), 70, 'K`W', 'JS[8,', '8V', make_timestamp(2052, 3, 15, 4, 17, 54));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(124, 134000, make_timestamp(2077, 6, 18, 20, 44, 2), null::timestamp, make_timestamp(2077, 1, 23, 6, 51, 21), -14.6, null::text);
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(125, 135000, make_timestamp(2095, 1, 8, 0, 29, 34), make_timestamp(2054, 9, 23, 11, 45, 5), null::timestamp, -0.0, 'S#');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(126, 136000, -7, -4.66, -0, -0, null::int4, make_timestamp(2055, 2, 27, 11, 15, 32), -9, make_timestamp(2082, 7, 15, 16, 22, 23), 'c');
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(127, 137000, make_timestamp(1981, 8, 11, 13, 23, 1), -95.65, make_timestamp(2072, 11, 4, 18, 18, 28), 12, '', '4+Ki', 'IO&-a', make_timestamp(2061, 5, 17, 19, 19, 40));
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(128, 138000, make_timestamp(2049, 3, 3, 18, 25, 15), make_timestamp(2035, 9, 15, 9, 25, 1), make_timestamp(2002, 1, 26, 3, 47, 6), null::numeric, 'f');
insert into t0 (vkey, pkey, c0, c1, c2, c3, c4) values 
(129, 139000, make_timestamp(2031, 11, 18, 16, 34, 29), make_timestamp(2099, 5, 10, 9, 31, 28), make_timestamp(2001, 10, 14, 22, 41, 45), 0.0, null::text);
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(130, 140000, make_timestamp(2000, 1, 13, 10, 10, 53), 0.0, make_timestamp(2103, 4, 6, 2, 36, 31), 20, 'V.', 'z', 'L', make_timestamp(1990, 9, 7, 19, 9, 33));
insert into t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) values 
(131, 141000, null::timestamp, -41.76, make_timestamp(2024, 12, 15, 22, 56, 39), -24, 'f>iF', null::text, '9', make_timestamp(2057, 3, 9, 6, 24, 27));
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(132, 142000, -59, null::numeric, -0, -0, -0, make_timestamp(2001, 7, 4, 3, 5, 0), -0, make_timestamp(2013, 11, 24, 2, 9, 13), 'hRN,');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(133, 143000, 39, 83.16, 33, -0, 66, make_timestamp(2048, 11, 19, 21, 41, 51), 0, make_timestamp(2042, 11, 9, 12, 30, 6), '&5');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(135, 145000, -10, null::numeric, -30, -0, 63, make_timestamp(2038, 7, 4, 21, 2, 35), 19, make_timestamp(2020, 7, 1, 3, 34, 55), 'H`aS');
insert into t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) values 
(136, 146000, 2, null::numeric, 11, -85, 78, make_timestamp(2020, 8, 15, 6, 27, 43), -79, make_timestamp(1988, 7, 6, 15, 23, 24), 'P0.6');
