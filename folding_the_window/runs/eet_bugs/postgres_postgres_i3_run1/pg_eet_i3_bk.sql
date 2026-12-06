--
-- PostgreSQL database dump
--

\restrict 1oTSMOTe6Rn9YmMeJ7K2PxPkSFUXQT9efBsVCIB9xAqtck4MPCI1NkW9T0jEln7

-- Dumped from database version 20devel
-- Dumped by pg_dump version 20devel

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: t0; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t0 (
    vkey integer NOT NULL,
    pkey integer,
    c0 timestamp without time zone,
    c1 timestamp without time zone,
    c2 timestamp without time zone,
    c3 numeric,
    c4 text
);


ALTER TABLE public.t0 OWNER TO postgres;

--
-- Name: t1; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t1 (
    vkey integer,
    pkey integer,
    c5 integer NOT NULL,
    c6 numeric,
    c7 integer,
    c8 integer,
    c9 integer,
    c10 timestamp without time zone,
    c11 integer,
    c12 timestamp without time zone,
    c13 text
);


ALTER TABLE public.t1 OWNER TO postgres;

--
-- Name: t2; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t2 (
    vkey integer NOT NULL,
    pkey integer,
    c14 timestamp without time zone,
    c15 numeric,
    c16 timestamp without time zone,
    c17 integer,
    c18 text,
    c19 text,
    c20 text,
    c21 timestamp without time zone
);


ALTER TABLE public.t2 OWNER TO postgres;

--
-- Name: t3; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.t3 AS
 SELECT vkey AS c_0,
    stddev_pop(pkey) AS c_1,
    max(c10) AS c_2,
    sum(( SELECT min(t2.c15) AS min
           FROM public.t2)) AS c_3,
    min(timestamp_smaller(c10, c12)) AS c_4
   FROM public.t1 ref_0
  WHERE ((((pkey >= ascii(( SELECT t0.c4
           FROM public.t0
          ORDER BY t0.c4
         OFFSET 1
         LIMIT 1))) AND (pkey <= textlen(( SELECT max(t0.c4) AS max
           FROM public.t0)))) OR (regexp_like(c13, ( SELECT max(t0.c4) AS max
           FROM public.t0)) IN ( SELECT DISTINCT true AS c_0
           FROM public.t1 ref_1
          WHERE false
        EXCEPT
         SELECT DISTINCT (((ref_2.c6 <> ref_0.c6) AND NULL::boolean) OR NULL::boolean) AS c_0
           FROM public.t1 ref_2
          WHERE (ref_2.pkey >= ( SELECT ref_2.c8 AS c_0
                   FROM public.t2 ref_3
                  WHERE false
                  ORDER BY ref_2.c8
                 LIMIT 1))))) AND true AND (( SELECT t2.vkey
           FROM public.t2
          ORDER BY t2.vkey
         OFFSET 2
         LIMIT 1) >= ( SELECT t0.vkey
           FROM public.t0
          ORDER BY t0.vkey
         OFFSET 22
         LIMIT 1)))
  GROUP BY vkey
 HAVING (stddev_pop(pkey) IN ( SELECT 67.5 AS c_0
           FROM (public.t2 ref_9
             LEFT JOIN public.t0 ref_10 ON ((ref_9.c20 = ref_10.c4)))
          WHERE (min(ref_0.c12) <> ref_10.c1)
        UNION ALL
         SELECT var_pop(ref_0.c11) AS c_0
           FROM (public.t1 ref_11
             CROSS JOIN public.t1 ref_12)
          WHERE ((var_pop(ref_0.pkey) <= stddev_samp(ref_0.c5)) AND (NULL::boolean AND ((true AND (NULL::boolean OR (NOT (NOT (min(ref_0.c13) ~~ 'V%_'::text))))) OR (var_samp(ref_0.c5) <= variance(ref_0.c9)))))));


ALTER VIEW public.t3 OWNER TO postgres;

--
-- Data for Name: t0; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t0 (vkey, pkey, c0, c1, c2, c3, c4) FROM stdin;
1	11000	1993-05-02 20:04:09	2084-06-12 03:12:11	2076-02-17 06:44:19	0.0	O<E
9	19000	2098-01-16 12:24:31	2078-08-12 07:31:21	2080-01-03 22:25:44	0.0	+A
10	20000	1970-07-13 05:54:12	2015-05-01 04:18:19	2066-05-27 10:22:28	-90.34	!8&A
11	21000	2105-08-12 06:59:20	2064-07-07 23:15:25	2092-12-01 03:18:54	-66.36	
12	22000	2003-10-07 13:34:54	1976-10-21 22:01:52	2022-06-28 07:09:47	-7.17	\N
14	24000	2066-11-04 13:51:56	2104-12-26 13:08:36	2035-12-06 19:19:42	\N	AW!
18	28000	2090-06-06 07:24:18	1974-11-15 15:08:52	2094-03-10 09:42:24	-48.13	Z<
23	33000	1980-03-17 06:18:38	1972-05-06 02:17:01	2071-04-16 10:51:38	75.28	Txy
26	36000	2053-12-20 16:35:24	2089-01-05 07:01:56	2079-07-08 02:42:04	55.78	D~
28	38000	2001-05-11 22:24:09	1976-07-18 16:53:35	\N	-6.18	
29	39000	2050-12-12 10:38:36	\N	2002-01-25 11:36:28	26.94	\N
30	40000	2055-07-21 20:53:27	1972-12-26 05:06:58	2073-02-12 09:34:04	-46.16	#oX
31	41000	2072-10-13 11:02:36	2037-09-24 10:22:48	1991-04-11 05:13:58	6.5	r5?
34	44000	1976-12-05 16:04:34	2083-11-13 03:58:03	2101-03-19 23:49:19	0.0	m>}
37	47000	2078-12-02 00:27:30	\N	2008-05-25 06:25:28	-97.61	.Q,:
38	48000	2043-01-22 20:56:12	2013-01-01 11:26:15	2046-02-19 09:05:47	-25.78	\N
39	49000	2005-10-17 19:00:41	2041-04-01 16:24:06	2086-03-12 06:16:32	-44.31	UE
44	54000	\N	\N	2065-12-27 22:36:51	-63.10	
45	55000	\N	1982-01-10 12:14:51	\N	0.0	YMfE
47	57000	2054-07-03 14:17:42	2031-03-05 00:59:49	2000-02-07 22:40:33	33.36	iWX<C
52	62000	2072-06-19 01:17:00	2100-11-04 09:26:25	2054-01-04 00:08:58	-6.87	XS
53	63000	\N	2056-02-24 00:23:23	\N	96.45	\N
54	64000	2011-02-11 01:01:11	2000-05-12 20:54:39	2039-07-28 06:06:14	-30.66	2w:
55	65000	2005-05-18 23:58:33	1981-04-11 09:27:59	2087-03-27 15:06:27	0.0	s*GP
58	68000	2002-12-06 13:15:33	2079-12-06 21:25:15	2088-05-06 16:42:28	0.0	)n*7U
60	70000	\N	2000-10-23 05:36:21	2024-09-14 08:20:38	49.93	\N
61	71000	2087-01-21 05:50:09	2079-05-13 02:26:36	1973-01-07 08:23:51	76.57	?J|EO
62	72000	2099-07-26 13:20:44	\N	2025-12-02 06:34:58	0.0	4l
63	73000	1995-11-28 04:06:08	1981-08-27 12:30:34	2095-10-23 07:57:00	-59.23	u52q
65	75000	2037-12-20 19:47:51	1980-09-02 23:35:38	2048-08-06 01:23:39	-84.28	fm
67	77000	2089-05-13 22:00:42	2101-09-14 10:23:47	2083-06-14 08:01:17	-14.91	
69	79000	\N	2072-10-09 15:24:00	1992-02-22 21:31:02	\N	q
78	88000	1973-08-22 00:50:55	2062-09-20 09:08:31	2105-09-22 16:11:37	0.0	\N
79	89000	\N	2010-03-05 23:05:13	2006-09-09 10:13:05	53.63	.
80	90000	2001-05-12 22:15:06	2074-01-01 20:28:12	2080-11-08 14:36:34	-100.83	)a=g
83	93000	2022-04-27 00:21:01	2087-07-27 10:29:56	1997-09-02 13:38:30	-16.35	L]
87	97000	2060-07-20 21:26:31	2069-01-23 03:16:28	2004-10-20 05:29:52	0.0	\N
89	99000	2095-12-25 10:44:26	2094-07-09 08:26:21	2084-06-01 14:12:51	-9.26	6zl.
94	104000	2070-08-15 03:41:20	2002-08-26 00:53:23	\N	-100.61	a
99	109000	2090-11-14 15:53:04	2104-07-02 01:26:23	2007-01-24 15:32:01	-73.15	j
100	110000	1970-04-15 06:48:54	2048-03-11 16:32:12	2097-01-15 00:24:01	-3.57	*q6
101	111000	2002-08-23 20:38:14	\N	1989-04-02 02:44:11	0.0	!)
106	116000	2034-02-03 03:53:31	2097-01-27 17:44:35	2027-07-26 06:54:34	\N	L<Ov
107	117000	2003-12-20 09:37:10	2053-10-27 01:41:11	2060-11-28 12:15:07	38.59	\N
108	118000	2053-08-25 22:02:01	2035-03-10 13:13:25	2070-03-18 05:42:55	0.0	QMLJ
114	124000	2034-07-07 04:57:45	2062-12-10 13:38:51	2028-06-18 05:35:35	-42.50	uX~
115	125000	2099-05-02 06:03:20	2043-09-28 17:17:28	2096-03-04 07:31:35	0.0	g$755
116	126000	2084-11-15 04:44:23	2007-11-09 19:02:50	2045-04-22 20:02:47	-65.41	
117	127000	1984-12-22 13:58:46	1988-04-02 02:25:33	\N	\N	Zk
122	132000	1995-01-27 10:00:13	1993-11-15 12:04:00	1989-11-04 17:56:39	81.65	zZ<
124	134000	2077-06-18 20:44:02	\N	2077-01-23 06:51:21	-14.6	\N
125	135000	2095-01-08 00:29:34	2054-09-23 11:45:05	\N	0.0	S#
128	138000	2049-03-03 18:25:15	2035-09-15 09:25:01	2002-01-26 03:47:06	\N	f
129	139000	2031-11-18 16:34:29	2099-05-10 09:31:28	2001-10-14 22:41:45	0.0	\N
\.


--
-- Data for Name: t1; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t1 (vkey, pkey, c5, c6, c7, c8, c9, c10, c11, c12, c13) FROM stdin;
5	15000	45	0.0	52	-26	0	\N	-84	1987-07-09 20:17:32	?2d,l
16	26000	-2	0.0	\N	-34	-14	2077-05-18 10:34:32	-92	2005-05-18 13:04:17	=Pr
20	30000	84	-95.57	24	17	-88	2014-10-24 20:39:15	0	2008-03-07 03:35:14	(s[y
21	31000	-20	0.0	53	18	-15	1975-08-19 17:14:00	0	1989-01-16 04:44:36	;lI ;
22	32000	35	\N	24	-86	-41	2023-08-09 00:44:05	0	2067-09-09 04:30:39	<
27	37000	0	-19.99	0	19	0	2028-09-07 01:10:41	20	\N	H
32	42000	3	-3.53	\N	\N	0	2083-10-28 19:58:36	0	2059-08-28 13:59:04	P$eN
33	43000	-25	-21.49	0	\N	-88	2031-05-28 09:14:52	\N	\N	
36	46000	86	\N	0	0	-37	2038-10-21 21:22:51	-27	1970-11-15 16:17:20	]L8
46	56000	-5	55.35	0	-10	-21	2043-05-09 18:17:46	-47	\N	c0w&
57	67000	-12	33.67	\N	0	34	1991-10-11 02:13:36	-72	2044-07-10 08:12:23	
74	84000	44	-42.70	-79	26	-43	2094-09-12 15:52:19	0	2055-06-07 23:50:55	)g
75	85000	-94	0.0	0	67	21	1987-03-17 17:17:49	0	2067-11-23 03:26:57	
76	86000	52	21.12	-17	61	50	2017-04-18 18:50:03	-15	2068-01-07 02:53:37	?s`)
88	98000	-4	-67.86	-71	69	-73	2003-11-16 09:53:42	0	2100-04-12 10:47:17	qmn
93	103000	-28	39.44	89	69	-42	1992-04-28 02:47:07	22	2096-05-01 15:01:47	v1CO)
96	106000	-84	74.57	-94	0	40	2082-06-25 21:08:17	-21	2081-04-27 15:11:16	9!D
98	108000	-61	-59.65	-35	0	40	2062-06-25 14:40:42	0	2054-01-26 13:40:51	H
104	114000	-56	42.8	17	78	0	2090-03-16 12:26:35	0	2095-10-18 08:33:17	
118	128000	75	-80.76	-86	35	26	2028-10-04 01:52:53	-82	1982-05-16 10:19:00	
126	136000	-7	-4.66	0	0	\N	2055-02-27 11:15:32	-9	2082-07-15 16:22:23	c
132	142000	-59	\N	0	0	0	2001-07-04 03:05:00	0	2013-11-24 02:09:13	hRN,
133	143000	39	83.16	33	0	66	2048-11-19 21:41:51	0	2042-11-09 12:30:06	&5
135	145000	-10	\N	-30	0	63	2038-07-04 21:02:35	19	2020-07-01 03:34:55	H`aS
136	146000	2	\N	11	-85	78	2020-08-15 06:27:43	-79	1988-07-06 15:23:24	P0.6
\.


--
-- Data for Name: t2; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t2 (vkey, pkey, c14, c15, c16, c17, c18, c19, c20, c21) FROM stdin;
2	12000	2050-02-12 21:36:56	97.11	1973-04-28 12:58:08	7	/#	\N	6,9B	2012-07-28 17:56:06
3	13000	2083-04-26 22:34:45	-46.76	2084-10-10 10:26:11	25	6.	,	Kkpz	2087-11-20 19:55:07
4	14000	\N	-72.15	1975-06-21 23:49:27	-57		z	Vh$=$	1979-06-03 23:55:10
7	17000	2087-09-08 23:55:38	-42.46	1995-02-10 05:32:48	-27	>i	}?1~*	H}	2092-10-12 04:24:14
8	18000	2002-02-05 21:45:48	-51.89	2077-03-10 05:35:08	0	1		\N	\N
13	23000	2006-08-26 07:05:22	0.0	2004-02-05 07:00:25	-27	NUQEa	358	SY>	2062-09-27 03:25:45
17	27000	1995-07-03 16:47:09	0.0	2042-05-24 03:38:15	-42	Y>8	^	*j4&$	2022-12-10 20:13:57
24	34000	2007-11-08 12:15:06	0.0	2051-07-14 18:39:21	-58	)o	.A7zH	9,	2005-02-28 04:20:09
25	35000	2082-12-05 12:32:30	\N	1983-10-24 19:56:30	0	?e			\N
35	45000	2086-08-05 06:12:26	10.8	1995-07-04 00:11:53	0	o(		3-2Y9	2090-06-06 17:44:04
40	50000	2074-05-23 03:39:55	0.0	2064-10-20 22:04:42	-87	3MLS	+V213	hfo	2024-04-06 18:55:20
42	52000	\N	-67.90	2052-01-20 16:27:26	31	\N	e`Aa.		2079-08-20 16:58:05
48	58000	2095-03-13 07:13:53	-100.71	2028-12-09 17:21:27	-8	Om>0]	utA		2022-06-15 05:52:25
66	76000	\N	35.92	2004-01-07 18:32:52	0	\N	Ed:j	J#.[	2039-04-22 11:13:29
68	78000	2073-11-24 04:41:39	0.0	\N	-92	\N		\N	\N
71	81000	\N	32.8	2049-12-03 04:12:23	33	D		^9CHK	2028-02-16 08:27:12
72	82000	1990-12-05 15:15:03	-71.18	\N	0	RQPx@	Xo9K	\N	2065-01-22 10:19:16
77	87000	2020-05-26 14:03:52	0.0	1991-12-17 23:41:41	-3	\N	pKGg	GtQ	2094-08-25 11:37:42
81	91000	2031-08-16 22:54:19	0.0	2096-08-13 09:59:15	37	#	<vWW	(5U	2085-11-11 10:48:12
82	92000	2049-09-05 18:30:13	0.0	\N	2	,	JtO)u	o)4	2012-03-17 13:46:15
84	94000	\N	5.43	1987-06-05 03:37:27	-46	#DPol	r+N	]<	2050-12-06 13:59:28
86	96000	2022-06-03 10:40:35	37.44	\N	\N	`HsPM		}.	2080-10-11 02:52:30
92	102000	2046-01-01 11:22:41	0.0	2094-03-05 08:37:43	62	g	:&Z	gV	2095-07-02 15:56:13
95	105000	2000-10-04 12:56:30	\N	\N	-74	Unv/	IW	\N	2043-06-15 14:23:26
97	107000	2030-12-17 21:11:27	0.0	2034-11-17 12:29:44	84	\N	.8	8Y|i	2008-03-13 15:38:16
103	113000	2080-06-26 12:49:58	\N	\N	-34	j=L	(F{,.	p	\N
105	115000	1977-01-18 05:03:41	0.0	2058-03-01 19:54:31	0	\N	D=P Z	(	2013-03-06 02:03:15
113	123000	1990-03-02 07:35:09	0.0	1977-08-14 19:55:52	0	p[CU	ORIaV	l	2001-11-01 09:56:01
119	129000	1998-05-16 16:22:21	\N	1985-11-20 09:34:17	0	.B6		x	2023-05-02 19:57:04
120	130000	2027-08-14 08:30:44	29.83	1976-12-16 04:21:48	-96	u	UkT	5(	2014-03-02 21:45:31
123	133000	2106-08-05 04:57:32	0.0	2021-05-04 15:47:34	70	K`W	JS[8,	8V	2052-03-15 04:17:54
127	137000	1981-08-11 13:23:01	-95.65	2072-11-04 18:18:28	12		4+Ki	IO&-a	2061-05-17 19:19:40
130	140000	2000-01-13 10:10:53	0.0	2103-04-06 02:36:31	20	V.	z	L	1990-09-07 19:09:33
131	141000	\N	-41.76	2024-12-15 22:56:39	-24	f>iF	\N	9	2057-03-09 06:24:27
\.


--
-- Name: t0 t0_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t0
    ADD CONSTRAINT t0_pkey PRIMARY KEY (vkey);


--
-- Name: t1 t1_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t1
    ADD CONSTRAINT t1_pkey PRIMARY KEY (c5);


--
-- Name: t2 t2_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t2
    ADD CONSTRAINT t2_pkey PRIMARY KEY (vkey);


--
-- Name: i0; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i0 ON public.t2 USING btree (c19, pkey, c20, c18, c17, vkey, c15);


--
-- Name: i1; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i1 ON public.t0 USING btree (vkey, c0, c1, c3 DESC, c4);


--
-- Name: i10; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i10 ON public.t0 USING btree (c0, c2, vkey DESC);


--
-- Name: i11; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i11 ON public.t0 USING btree (c0, c4 DESC, c1 DESC, c3);


--
-- Name: i2; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i2 ON public.t2 USING btree (c20 DESC, vkey);


--
-- Name: i3; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i3 ON public.t0 USING btree (c0 DESC, vkey, c3 DESC, c1, c2, pkey, c4);


--
-- Name: i4; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i4 ON public.t1 USING btree (c12, c11 DESC, vkey DESC, c13, c5 DESC, c8);


--
-- Name: i5; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i5 ON public.t2 USING btree (c17 DESC, c18);


--
-- Name: i6; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i6 ON public.t0 USING btree (c3, pkey, c0, vkey, c2 DESC, c1 DESC);


--
-- Name: i7; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i7 ON public.t2 USING btree (c21);


--
-- Name: i8; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i8 ON public.t2 USING btree (vkey, c21, c17, c15, c16, pkey);


--
-- Name: i9; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i9 ON public.t1 USING btree (c12, c10 DESC);


--
-- PostgreSQL database dump complete
--

\unrestrict 1oTSMOTe6Rn9YmMeJ7K2PxPkSFUXQT9efBsVCIB9xAqtck4MPCI1NkW9T0jEln7

