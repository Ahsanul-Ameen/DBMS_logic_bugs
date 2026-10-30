create table t0 ( 
vkey int4 ,
pkey int4 ,
c0 numeric ,
c1 int4 ,
c2 timestamp 
,
primary key(c0)
);
create table t1 ( 
vkey int4 ,
pkey int4 ,
c3 timestamp ,
c4 int4 ,
c5 text ,
c6 text ,
c7 text ,
c8 timestamp ,
c9 timestamp 
,
primary key(c4)
);
create table t2 ( 
vkey int4 ,
pkey int4 ,
c10 text ,
c11 numeric ,
c12 text ,
c13 int4 ,
c14 numeric ,
c15 numeric 
,
primary key(vkey)
);
create table t3 ( 
vkey int4 ,
pkey int4 ,
c16 int4 ,
c17 numeric ,
c18 timestamp ,
c19 text ,
c20 timestamp 
,
primary key(c17)
);
create table t4 ( 
vkey int4 ,
pkey int4 ,
c21 timestamp ,
c22 text 
,
primary key(pkey)
);
create view t5 as 
select  
    (select c20 from t3 order by t3.c20 limit 1 offset 4)
       as c_0, 
    pg_catalog.scale(case when (((select c22 from t4 order by t4.c22 limit 1 offset 6)
            ) <> (ref_1.c19)) then ((select c17 from t3 order by t3.c17 limit 1 offset 51)
          ) else ((select pg_catalog.var_samp(t3.c17) from t3)
          ) end
        ) as c_1, 
    ref_1.c20 as c_2, 
    case when (((ref_0.c1) between ((select vkey from t3 order by t3.vkey limit 1 offset 3)
            ) and (ref_2.pkey)) 
        and (false::bool)) then (pg_catalog.every((((ref_1.c19) <> ((select pg_catalog.max(t3.c19) from t3)
                  )) 
              and (false::bool)) > (false::bool)) over (partition by ref_1.c18 order by ref_0.vkey asc, ref_0.pkey asc, ref_0.c0 asc, ref_0.c1 asc, ref_0.c2 asc, ref_1.vkey desc, ref_1.pkey asc, ref_1.c16 asc, ref_1.c17 asc, ref_1.c18 asc, ref_1.c19 desc, ref_1.c20 desc, ref_2.vkey asc, ref_2.pkey desc, ref_2.c21 desc, ref_2.c22 asc)) else ((ref_2.c22) ~* ((select c10 from t2 order by t2.c10 limit 1 offset 6)
          )) end
       as c_3, 
    case when (((((select vkey from t4 order by t4.vkey limit 1 offset 5)
              ) <= ((select vkey from t3 order by t3.vkey limit 1 offset 3)
              )) <> (true::bool)) 
        or (((select pg_catalog.stddev(t0.c0) from t0)
            ) is not null)) then (ref_1.c19) else (ref_1.c19) end
       as c_4, 
    pg_catalog.ascii(ref_2.c22) as c_5, 
    ref_1.pkey as c_6, 
    pg_catalog.btint4cmp(-88,
      -60) as c_7, 
    (select pg_catalog.min(t3.c17) from t3)
       as c_8, 
    (select pg_catalog.variance(t3.vkey) from t3)
       as c_9, 
    ref_0.pkey as c_10, 
    ref_1.vkey as c_11, 
    (select c10 from t2 order by t2.c10 limit 1 offset 6)
       as c_12, 
    ref_2.pkey as c_13
  from 
    (t0 as ref_0
      inner join (t3 as ref_1
        left outer join t4 as ref_2
        on (ref_1.c16 = ref_2.vkey ))
      on (ref_0.pkey = ref_1.vkey ))
  where exists (
    select  
        pg_catalog.bttext_pattern_cmp(ref_2.c22,
          ref_1.c19) as c_0, 
        (ref_6.pkey) >= ( 
          select  
              ref_7.vkey as c_0
            from 
              (t3 as ref_7
                inner join t4 as ref_8
                on (ref_7.vkey = ref_8.vkey ))
            where exists (
              select distinct 
                  ref_9.pkey as c_0, 
                  ref_9.c1 as c_1, 
                  (select c8 from t1 order by t1.c8 limit 1 offset 2)
                     as c_2, 
                  ref_9.c0 as c_3, 
                  ref_9.c0 as c_4, 
                  (select pg_catalog.max(t1.vkey) from t1)
                     as c_5, 
                  ref_9.vkey as c_6
                from 
                  t0 as ref_9
                where (2) <= ((select pg_catalog.bit_xor(t2.vkey) from t2)
                    ))
            order by c_0 desc
             limit 1) as c_1, 
        ref_6.pkey as c_2, 
        ref_6.c21 as c_3, 
        (ref_1.vkey) | (pg_catalog.gin_compare_jsonb(ref_2.c22,
            ref_6.c22)) as c_4
      from 
        t4 as ref_6
      where false::bool);
create view t6 as 
select  
    (ref_0.c20) >= (coalesce(make_timestamp(2101, 1, 10, 18, 16, 59), ref_1.c21)) as c_0
  from 
    (t3 as ref_0
      full outer join t4 as ref_1
      on (ref_0.c19 = ref_1.c22 ))
  where (ref_1.c22) !~~* (pg_catalog.substring(ref_1.c22,
      (select vkey from t4 order by t4.vkey limit 1 offset 2)
        ,
      ref_0.c16));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(1, 11000, '', null::numeric, 'cOu8', null::int4, -37.4, 58.20);
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(2, 12000, make_timestamp(1983, 6, 7, 18, 34, 50), -6, '[CH&', '', ',8! z', make_timestamp(2005, 5, 3, 19, 51, 53), make_timestamp(1990, 10, 10, 23, 39, 34));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(4, 14000, 'X', 1.16, 't0@', 88, 0.0, null::numeric);
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(5, 15000, 'gL', -0.0, 'us,+', null::int4, null::numeric, null::numeric);
insert into t0 (vkey, pkey, c0, c1, c2) values 
(6, 16000, -30.95, 50, make_timestamp(2039, 4, 19, 2, 32, 3));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(7, 17000, 25, 0.0, make_timestamp(2054, 7, 7, 15, 7, 41), 'r~e', make_timestamp(2082, 4, 26, 20, 14, 52));
insert into t4 (vkey, pkey, c21, c22) values 
(8, 18000, make_timestamp(1987, 5, 16, 8, 33, 23), 'E?,y');
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(9, 19000, make_timestamp(2032, 2, 25, 0, 40, 12), -95, '', 'T6', '&', make_timestamp(2059, 9, 8, 2, 19, 23), make_timestamp(2059, 8, 7, 4, 13, 34));
insert into t4 (vkey, pkey, c21, c22) values 
(10, 20000, null::timestamp, '}T');
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(11, 21000, make_timestamp(1980, 5, 3, 9, 56, 34), 18, '', ']MpO', 'X', make_timestamp(1974, 9, 12, 13, 26, 42), make_timestamp(2069, 8, 18, 9, 18, 28));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(12, 22000, null::int4, -38.100, make_timestamp(2057, 3, 17, 11, 16, 6), '', make_timestamp(2079, 4, 15, 12, 8, 42));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(13, 23000, make_timestamp(2088, 7, 12, 1, 19, 58), 0, 'U+g@', null::text, '9Z8M0', make_timestamp(2101, 2, 22, 17, 31, 34), null::timestamp);
insert into t4 (vkey, pkey, c21, c22) values 
(14, 24000, null::timestamp, 'aEt');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(15, 25000, 49.88, 0, make_timestamp(1974, 5, 24, 5, 14, 34));
insert into t4 (vkey, pkey, c21, c22) values 
(16, 26000, make_timestamp(1997, 5, 22, 18, 35, 33), 'Q$#a');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(17, 27000, -10.61, 0, make_timestamp(1990, 2, 17, 18, 48, 25));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(18, 28000, -0, 20.81, make_timestamp(2094, 2, 4, 5, 3, 54), '', make_timestamp(1988, 3, 2, 19, 41, 55));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(19, 29000, '&Re@', -58.70, 'Vbya', null::int4, null::numeric, -0.0);
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(20, 30000, '~t5l!', -0.0, 'UMB[', -89, -0.0, -0.0);
insert into t0 (vkey, pkey, c0, c1, c2) values 
(22, 32000, 73.22, 30, make_timestamp(2003, 10, 10, 1, 9, 42));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(23, 33000, make_timestamp(2029, 2, 13, 1, 59, 41), 58, null::text, 'DT<', '', null::timestamp, make_timestamp(1985, 9, 5, 20, 6, 41));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(24, 34000, make_timestamp(2003, 10, 18, 0, 54, 11), 3, '@Z', '^AY', 'H', make_timestamp(2102, 4, 20, 5, 27, 24), make_timestamp(2089, 9, 6, 3, 0, 22));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(25, 35000, '8&,>j', null::numeric, '?*Zt2', 54, -0.0, 97.93);
insert into t4 (vkey, pkey, c21, c22) values 
(27, 37000, make_timestamp(2005, 8, 14, 4, 47, 48), '*G!');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(28, 38000, -54.5, null::int4, make_timestamp(2068, 7, 11, 1, 13, 58));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(29, 39000, 0, 15.38, make_timestamp(2053, 4, 1, 19, 57, 28), '^gu', make_timestamp(1994, 5, 26, 19, 57, 41));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(30, 40000, 'Hh}&', -0.0, ')^<', 0, 0.0, 40.79);
insert into t0 (vkey, pkey, c0, c1, c2) values 
(31, 41000, -18.96, 47, make_timestamp(2000, 2, 7, 14, 42, 53));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(32, 42000, 0.0, 31, make_timestamp(1993, 5, 15, 10, 4, 4));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(33, 43000, '', 87.33, 'N|^', 0, 84.81, -59.40);
insert into t4 (vkey, pkey, c21, c22) values 
(35, 45000, make_timestamp(2105, 3, 7, 0, 41, 39), 'u');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(37, 47000, 17.51, 50, make_timestamp(2040, 8, 4, 23, 20, 21));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(39, 49000, '{V', 42.27, null::text, null::int4, -55.61, -57.70);
insert into t0 (vkey, pkey, c0, c1, c2) values 
(40, 50000, 99.70, -88, make_timestamp(2003, 1, 20, 17, 38, 9));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(41, 51000, -22.7, -27, make_timestamp(2014, 12, 6, 21, 6, 38));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(42, 52000, -0, -89.30, make_timestamp(2098, 8, 1, 22, 35, 21), 'N', make_timestamp(2001, 10, 27, 16, 57, 36));
insert into t4 (vkey, pkey, c21, c22) values 
(43, 53000, make_timestamp(1986, 9, 17, 2, 46, 45), '2e');
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(44, 54000, make_timestamp(2090, 2, 27, 4, 43, 50), -65, 'n&', '', '', make_timestamp(2009, 9, 20, 20, 20, 40), make_timestamp(2005, 6, 8, 4, 40, 4));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(45, 55000, '>', 53.81, '@Y)M6', 3, 0.0, null::numeric);
insert into t4 (vkey, pkey, c21, c22) values 
(46, 56000, make_timestamp(2009, 12, 16, 4, 2, 19), null::text);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(48, 58000, 4, -46.45, make_timestamp(1992, 6, 5, 22, 46, 37), 'g8^', make_timestamp(2052, 4, 4, 4, 50, 58));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(49, 59000, make_timestamp(2093, 5, 11, 19, 52, 35), -27, 'W', 'C', 'a~', make_timestamp(2000, 5, 26, 21, 55, 50), make_timestamp(2023, 2, 3, 11, 0, 42));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(50, 60000, '', 14.35, '', null::int4, -92.79, 0.0);
insert into t4 (vkey, pkey, c21, c22) values 
(52, 62000, make_timestamp(2094, 3, 11, 0, 18, 38), 'n');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(53, 63000, -66.93, null::int4, make_timestamp(2047, 2, 28, 21, 56, 58));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(54, 64000, make_timestamp(1985, 12, 12, 23, 56, 8), -14, '(o', '(IE', 'fyL', make_timestamp(2078, 10, 20, 22, 32, 29), null::timestamp);
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(55, 65000, 'w', 20.50, null::text, 97, 56.34, null::numeric);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(56, 66000, 50, -42.88, make_timestamp(1971, 5, 15, 8, 37, 51), '<S', null::timestamp);
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(57, 67000, make_timestamp(1984, 2, 5, 3, 3, 43), -90, 'R', 'H', 'f', make_timestamp(2038, 6, 6, 8, 27, 38), make_timestamp(2012, 7, 2, 0, 37, 15));
insert into t4 (vkey, pkey, c21, c22) values 
(58, 68000, make_timestamp(2011, 5, 21, 7, 2, 20), null::text);
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(59, 69000, make_timestamp(2057, 7, 11, 21, 58, 44), -31, 'U(Q', '', '+', make_timestamp(2005, 7, 17, 4, 47, 11), make_timestamp(2037, 6, 12, 3, 10, 20));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(60, 70000, 5, -11.22, make_timestamp(2105, 7, 10, 17, 59, 10), '1ao', make_timestamp(2085, 8, 7, 1, 54, 14));
insert into t4 (vkey, pkey, c21, c22) values 
(61, 71000, make_timestamp(2007, 1, 8, 1, 29, 27), ' ');
insert into t4 (vkey, pkey, c21, c22) values 
(62, 72000, make_timestamp(2069, 12, 13, 0, 42, 51), '');
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(63, 73000, make_timestamp(1980, 12, 4, 8, 42, 17), 11, null::text, '6X=U?', '', make_timestamp(2084, 2, 7, 6, 45, 28), make_timestamp(1981, 1, 3, 17, 27, 52));
insert into t4 (vkey, pkey, c21, c22) values 
(64, 74000, make_timestamp(2036, 6, 4, 13, 12, 22), 'X');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(65, 75000, -6.82, -47, make_timestamp(2039, 2, 25, 4, 15, 15));
insert into t4 (vkey, pkey, c21, c22) values 
(66, 76000, make_timestamp(2098, 5, 15, 7, 55, 9), '`xNAS');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(67, 77000, -44.12, -30, null::timestamp);
insert into t4 (vkey, pkey, c21, c22) values 
(68, 78000, make_timestamp(2084, 10, 4, 10, 34, 39), 'k');
insert into t4 (vkey, pkey, c21, c22) values 
(70, 80000, make_timestamp(2060, 10, 16, 23, 56, 2), null::text);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(72, 82000, -40, -29.34, null::timestamp, 'T', make_timestamp(1971, 2, 8, 6, 44, 24));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(73, 83000, null::text, 48.44, 'YG', -23, null::numeric, 16.31);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(74, 84000, -0, -81.19, make_timestamp(1991, 6, 11, 23, 10, 45), '[&&sS', make_timestamp(2049, 3, 1, 19, 37, 27));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(75, 85000, make_timestamp(2061, 6, 25, 9, 59, 40), -33, null::text, '+', 'j', make_timestamp(2081, 8, 19, 16, 3, 23), make_timestamp(2053, 7, 17, 20, 6, 39));
insert into t4 (vkey, pkey, c21, c22) values 
(76, 86000, make_timestamp(1990, 10, 11, 6, 17, 45), ',');
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(78, 88000, '', null::numeric, ' .p@q', -0, 0.0, 0.0);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(79, 89000, -0, -18.6, make_timestamp(1999, 12, 23, 8, 38, 52), 'R', make_timestamp(2083, 11, 22, 3, 41, 10));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(80, 90000, 1, 78.49, make_timestamp(2081, 11, 22, 11, 5, 38), ' Nc', make_timestamp(2103, 7, 22, 14, 8, 27));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(82, 92000, -29.82, 83, make_timestamp(2024, 12, 11, 21, 22, 48));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(83, 93000, -0, 83.90, make_timestamp(2100, 7, 21, 7, 28, 44), '1', make_timestamp(1995, 11, 26, 10, 0, 34));
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(84, 94000, '', -0.0, '', 0, 0.0, 83.49);
insert into t4 (vkey, pkey, c21, c22) values 
(85, 95000, make_timestamp(1983, 6, 28, 3, 14, 44), 'G');
insert into t0 (vkey, pkey, c0, c1, c2) values 
(86, 96000, 88.2, 0, null::timestamp);
insert into t0 (vkey, pkey, c0, c1, c2) values 
(88, 98000, 31.75, 13, make_timestamp(2039, 8, 23, 17, 3, 53));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(89, 99000, -33.29, 4, null::timestamp);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(90, 100000, 0, 74.33, make_timestamp(2075, 8, 27, 12, 45, 9), '', make_timestamp(2055, 3, 22, 7, 38, 24));
insert into t4 (vkey, pkey, c21, c22) values 
(92, 102000, make_timestamp(2098, 2, 25, 17, 23, 25), '#]L*X');
insert into t4 (vkey, pkey, c21, c22) values 
(94, 104000, make_timestamp(1990, 9, 10, 21, 8, 23), 'C');
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(95, 105000, 'e', -18.60, '?', 35, -52.66, -0.0);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(96, 106000, 57, 42.27, make_timestamp(2063, 2, 25, 2, 30, 59), '0aSB', make_timestamp(2050, 5, 19, 15, 34, 36));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(97, 107000, 0, 79.37, null::timestamp, 'Fdcu0', make_timestamp(2084, 1, 9, 13, 29, 49));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(98, 108000, null::timestamp, -5, null::text, 'x/', null::text, make_timestamp(1996, 10, 16, 18, 34, 48), make_timestamp(2104, 11, 8, 22, 36, 26));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(99, 109000, -98.99, 35, null::timestamp);
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(100, 110000, make_timestamp(2073, 10, 26, 10, 30, 6), -2, null::text, 'm# c', null::text, make_timestamp(2049, 9, 21, 22, 13, 34), make_timestamp(2106, 8, 3, 9, 50, 50));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(101, 111000, 45.40, 41, make_timestamp(2046, 6, 10, 13, 57, 15));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(102, 112000, -70.45, 76, make_timestamp(2093, 2, 22, 21, 36, 40));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(103, 113000, 25, 7.65, make_timestamp(1987, 9, 25, 19, 0, 48), 'Ln', make_timestamp(2104, 8, 25, 4, 40, 39));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(104, 114000, make_timestamp(2075, 12, 2, 20, 56, 3), -53, '', '', '>*', make_timestamp(2007, 7, 1, 6, 7, 57), make_timestamp(2039, 3, 23, 6, 56, 22));
insert into t0 (vkey, pkey, c0, c1, c2) values 
(105, 115000, -59.40, 0, make_timestamp(2087, 12, 26, 10, 44, 12));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(106, 116000, 0, 64.43, make_timestamp(2066, 4, 23, 7, 53, 9), null::text, make_timestamp(2001, 3, 11, 15, 29, 51));
insert into t4 (vkey, pkey, c21, c22) values 
(107, 117000, make_timestamp(1982, 8, 23, 15, 41, 58), 'dOWIn');
insert into t4 (vkey, pkey, c21, c22) values 
(108, 118000, make_timestamp(2076, 8, 23, 2, 53, 20), '');
insert into t4 (vkey, pkey, c21, c22) values 
(109, 119000, make_timestamp(2033, 3, 17, 16, 48, 42), 'fli');
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(110, 120000, 'aM^', -0.0, '6]', null::int4, -30.57, 53.86);
insert into t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) values 
(113, 123000, null::text, -0.0, 'Ia', 0, null::numeric, -0.0);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(114, 124000, 45, -61.88, make_timestamp(2106, 5, 17, 5, 49, 42), '$', make_timestamp(2010, 8, 12, 11, 27, 56));
insert into t4 (vkey, pkey, c21, c22) values 
(115, 125000, make_timestamp(2071, 10, 19, 5, 23, 12), 'xy,');
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(116, 126000, null::int4, -70.100, make_timestamp(2049, 12, 28, 0, 11, 16), 'p', make_timestamp(2096, 5, 23, 6, 24, 36));
insert into t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) values 
(118, 128000, make_timestamp(1986, 11, 24, 2, 23, 2), 21, '*C', null::text, '*', make_timestamp(2009, 1, 5, 11, 59, 19), null::timestamp);
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(120, 130000, -0, -97.90, make_timestamp(1976, 4, 18, 1, 43, 49), '', make_timestamp(2047, 3, 12, 15, 3, 52));
insert into t3 (vkey, pkey, c16, c17, c18, c19, c20) values 
(124, 134000, null::int4, 89.54, make_timestamp(2106, 7, 19, 0, 42, 13), '', make_timestamp(2077, 10, 26, 2, 55, 32));
insert into t4 (vkey, pkey, c21, c22) values 
(125, 135000, make_timestamp(2098, 12, 15, 22, 40, 42), 'IQ@4');
