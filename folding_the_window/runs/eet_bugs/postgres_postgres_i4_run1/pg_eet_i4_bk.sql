--
-- PostgreSQL database dump
--

\restrict hpt0FeL8VqbacJ5XrcOzEKQk3600i3TBc63tOgnusbdxN8LgmfTVWBx46xvVKk9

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
    vkey integer,
    pkey integer,
    c0 numeric NOT NULL,
    c1 integer,
    c2 timestamp without time zone
);


ALTER TABLE public.t0 OWNER TO postgres;

--
-- Name: t1; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t1 (
    vkey integer,
    pkey integer,
    c3 timestamp without time zone,
    c4 integer NOT NULL,
    c5 text,
    c6 text,
    c7 text,
    c8 timestamp without time zone,
    c9 timestamp without time zone
);


ALTER TABLE public.t1 OWNER TO postgres;

--
-- Name: t2; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t2 (
    vkey integer NOT NULL,
    pkey integer,
    c10 text,
    c11 numeric,
    c12 text,
    c13 integer,
    c14 numeric,
    c15 numeric
);


ALTER TABLE public.t2 OWNER TO postgres;

--
-- Name: t3; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t3 (
    vkey integer,
    pkey integer,
    c16 integer,
    c17 numeric NOT NULL,
    c18 timestamp without time zone,
    c19 text,
    c20 timestamp without time zone
);


ALTER TABLE public.t3 OWNER TO postgres;

--
-- Name: t4; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.t4 (
    vkey integer,
    pkey integer NOT NULL,
    c21 timestamp without time zone,
    c22 text
);


ALTER TABLE public.t4 OWNER TO postgres;

--
-- Name: t5; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.t5 AS
 SELECT ( SELECT t3.c20
           FROM public.t3
          ORDER BY t3.c20
         OFFSET 4
         LIMIT 1) AS c_0,
    scale(
        CASE
            WHEN (( SELECT t4.c22
               FROM public.t4
              ORDER BY t4.c22
             OFFSET 6
             LIMIT 1) <> ref_1.c19) THEN ( SELECT t3.c17
               FROM public.t3
              ORDER BY t3.c17
             OFFSET 51
             LIMIT 1)
            ELSE ( SELECT var_samp(t3.c17) AS var_samp
               FROM public.t3)
        END) AS c_1,
    ref_1.c20 AS c_2,
        CASE
            WHEN (((ref_0.c1 >= ( SELECT t3.vkey
               FROM public.t3
              ORDER BY t3.vkey
             OFFSET 3
             LIMIT 1)) AND (ref_0.c1 <= ref_2.pkey)) AND false) THEN every((((ref_1.c19 <> ( SELECT max(t3.c19) AS max
               FROM public.t3)) AND false) > false)) OVER (PARTITION BY ref_1.c18 ORDER BY ref_0.vkey, ref_0.pkey, ref_0.c0, ref_0.c1, ref_0.c2, ref_1.vkey DESC, ref_1.pkey, ref_1.c16, ref_1.c17, ref_1.c18, ref_1.c19 DESC, ref_1.c20 DESC, ref_2.vkey, ref_2.pkey DESC, ref_2.c21 DESC, ref_2.c22)
            ELSE (ref_2.c22 ~* ( SELECT t2.c10
               FROM public.t2
              ORDER BY t2.c10
             OFFSET 6
             LIMIT 1))
        END AS c_3,
        CASE
            WHEN (((( SELECT t4.vkey
               FROM public.t4
              ORDER BY t4.vkey
             OFFSET 5
             LIMIT 1) <= ( SELECT t3.vkey
               FROM public.t3
              ORDER BY t3.vkey
             OFFSET 3
             LIMIT 1)) <> true) OR (( SELECT stddev(t0.c0) AS stddev
               FROM public.t0) IS NOT NULL)) THEN ref_1.c19
            ELSE ref_1.c19
        END AS c_4,
    ascii(ref_2.c22) AS c_5,
    ref_1.pkey AS c_6,
    btint4cmp('-88'::integer, '-60'::integer) AS c_7,
    ( SELECT min(t3.c17) AS min
           FROM public.t3) AS c_8,
    ( SELECT variance(t3.vkey) AS variance
           FROM public.t3) AS c_9,
    ref_0.pkey AS c_10,
    ref_1.vkey AS c_11,
    ( SELECT t2.c10
           FROM public.t2
          ORDER BY t2.c10
         OFFSET 6
         LIMIT 1) AS c_12,
    ref_2.pkey AS c_13
   FROM (public.t0 ref_0
     JOIN (public.t3 ref_1
     LEFT JOIN public.t4 ref_2 ON ((ref_1.c16 = ref_2.vkey))) ON ((ref_0.pkey = ref_1.vkey)))
  WHERE (EXISTS ( SELECT bttext_pattern_cmp(ref_2.c22, ref_1.c19) AS c_0,
            (ref_6.pkey >= ( SELECT ref_7.vkey AS c_0
                   FROM (public.t3 ref_7
                     JOIN public.t4 ref_8 ON ((ref_7.vkey = ref_8.vkey)))
                  WHERE (EXISTS ( SELECT DISTINCT ref_9.pkey AS c_0,
                            ref_9.c1 AS c_1,
                            ( SELECT t1.c8
                                   FROM public.t1
                                  ORDER BY t1.c8
                                 OFFSET 2
                                 LIMIT 1) AS c_2,
                            ref_9.c0 AS c_3,
                            ref_9.c0 AS c_4,
                            ( SELECT max(t1.vkey) AS max
                                   FROM public.t1) AS c_5,
                            ref_9.vkey AS c_6
                           FROM public.t0 ref_9
                          WHERE (2 <= ( SELECT bit_xor(t2.vkey) AS bit_xor
                                   FROM public.t2))))
                  ORDER BY ref_7.vkey DESC
                 LIMIT 1)) AS c_1,
            ref_6.pkey AS c_2,
            ref_6.c21 AS c_3,
            (ref_1.vkey | gin_compare_jsonb(ref_2.c22, ref_6.c22)) AS c_4
           FROM public.t4 ref_6
          WHERE false));


ALTER VIEW public.t5 OWNER TO postgres;

--
-- Name: t6; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.t6 AS
 SELECT (ref_0.c20 >= COALESCE(make_timestamp(2101, 1, 10, 18, 16, (59)::double precision), ref_1.c21)) AS c_0
   FROM (public.t3 ref_0
     FULL JOIN public.t4 ref_1 ON ((ref_0.c19 = ref_1.c22)))
  WHERE (ref_1.c22 !~~* "substring"(ref_1.c22, ( SELECT t4.vkey
           FROM public.t4
          ORDER BY t4.vkey
         OFFSET 2
         LIMIT 1), ref_0.c16));


ALTER VIEW public.t6 OWNER TO postgres;

--
-- Data for Name: t0; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t0 (vkey, pkey, c0, c1, c2) FROM stdin;
6	16000	-30.95	50	2039-04-19 02:32:03
15	25000	49.88	0	1974-05-24 05:14:34
17	27000	-10.61	0	1990-02-17 18:48:25
22	32000	73.22	30	2003-10-10 01:09:42
28	38000	-54.5	\N	2068-07-11 01:13:58
31	41000	-18.96	47	2000-02-07 14:42:53
32	42000	0.0	31	1993-05-15 10:04:04
37	47000	17.51	50	2040-08-04 23:20:21
40	50000	99.70	-88	2003-01-20 17:38:09
41	51000	-22.7	-27	2014-12-06 21:06:38
53	63000	-66.93	\N	2047-02-28 21:56:58
65	75000	-6.82	-47	2039-02-25 04:15:15
67	77000	-44.12	-30	\N
82	92000	-29.82	83	2024-12-11 21:22:48
86	96000	88.2	0	\N
88	98000	31.75	13	2039-08-23 17:03:53
89	99000	-33.29	4	\N
99	109000	-98.99	35	\N
101	111000	45.40	41	2046-06-10 13:57:15
102	112000	-70.45	76	2093-02-22 21:36:40
105	115000	-59.40	0	2087-12-26 10:44:12
\.


--
-- Data for Name: t1; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t1 (vkey, pkey, c3, c4, c5, c6, c7, c8, c9) FROM stdin;
2	12000	1983-06-07 18:34:50	-6	[CH&		,8! z	2005-05-03 19:51:53	1990-10-10 23:39:34
9	19000	2032-02-25 00:40:12	-95		T6	&	2059-09-08 02:19:23	2059-08-07 04:13:34
11	21000	1980-05-03 09:56:34	18		]MpO	X	1974-09-12 13:26:42	2069-08-18 09:18:28
13	23000	2088-07-12 01:19:58	0	U+g@	\N	9Z8M0	2101-02-22 17:31:34	\N
23	33000	2029-02-13 01:59:41	58	\N	DT<		\N	1985-09-05 20:06:41
24	34000	2003-10-18 00:54:11	3	@Z	^AY	H	2102-04-20 05:27:24	2089-09-06 03:00:22
44	54000	2090-02-27 04:43:50	-65	n&			2009-09-20 20:20:40	2005-06-08 04:40:04
49	59000	2093-05-11 19:52:35	-27	W	C	a~	2000-05-26 21:55:50	2023-02-03 11:00:42
54	64000	1985-12-12 23:56:08	-14	(o	(IE	fyL	2078-10-20 22:32:29	\N
57	67000	1984-02-05 03:03:43	-90	R	H	f	2038-06-06 08:27:38	2012-07-02 00:37:15
59	69000	2057-07-11 21:58:44	-31	U(Q		+	2005-07-17 04:47:11	2037-06-12 03:10:20
63	73000	1980-12-04 08:42:17	11	\N	6X=U?		2084-02-07 06:45:28	1981-01-03 17:27:52
75	85000	2061-06-25 09:59:40	-33	\N	+	j	2081-08-19 16:03:23	2053-07-17 20:06:39
98	108000	\N	-5	\N	x/	\N	1996-10-16 18:34:48	2104-11-08 22:36:26
100	110000	2073-10-26 10:30:06	-2	\N	m# c	\N	2049-09-21 22:13:34	2106-08-03 09:50:50
104	114000	2075-12-02 20:56:03	-53			>*	2007-07-01 06:07:57	2039-03-23 06:56:22
118	128000	1986-11-24 02:23:02	21	*C	\N	*	2009-01-05 11:59:19	\N
\.


--
-- Data for Name: t2; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t2 (vkey, pkey, c10, c11, c12, c13, c14, c15) FROM stdin;
1	11000		\N	cOu8	\N	-37.4	58.20
4	14000	X	1.16	t0@	88	0.0	\N
5	15000	gL	0.0	us,+	\N	\N	\N
19	29000	&Re@	-58.70	Vbya	\N	\N	0.0
20	30000	~t5l!	0.0	UMB[	-89	0.0	0.0
25	35000	8&,>j	\N	?*Zt2	54	0.0	97.93
30	40000	Hh}&	0.0	)^<	0	0.0	40.79
33	43000		87.33	N|^	0	84.81	-59.40
39	49000	{V	42.27	\N	\N	-55.61	-57.70
45	55000	>	53.81	@Y)M6	3	0.0	\N
50	60000		14.35		\N	-92.79	0.0
55	65000	w	20.50	\N	97	56.34	\N
73	83000	\N	48.44	YG	-23	\N	16.31
78	88000		\N	 .p@q	0	0.0	0.0
84	94000		0.0		0	0.0	83.49
95	105000	e	-18.60	?	35	-52.66	0.0
110	120000	aM^	0.0	6]	\N	-30.57	53.86
113	123000	\N	0.0	Ia	0	\N	0.0
\.


--
-- Data for Name: t3; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t3 (vkey, pkey, c16, c17, c18, c19, c20) FROM stdin;
7	17000	25	0.0	2054-07-07 15:07:41	r~e	2082-04-26 20:14:52
12	22000	\N	-38.100	2057-03-17 11:16:06		2079-04-15 12:08:42
18	28000	0	20.81	2094-02-04 05:03:54		1988-03-02 19:41:55
29	39000	0	15.38	2053-04-01 19:57:28	^gu	1994-05-26 19:57:41
42	52000	0	-89.30	2098-08-01 22:35:21	N	2001-10-27 16:57:36
48	58000	4	-46.45	1992-06-05 22:46:37	g8^	2052-04-04 04:50:58
56	66000	50	-42.88	1971-05-15 08:37:51	<S	\N
60	70000	5	-11.22	2105-07-10 17:59:10	1ao	2085-08-07 01:54:14
72	82000	-40	-29.34	\N	T	1971-02-08 06:44:24
74	84000	0	-81.19	1991-06-11 23:10:45	[&&sS	2049-03-01 19:37:27
79	89000	0	-18.6	1999-12-23 08:38:52	R	2083-11-22 03:41:10
80	90000	1	78.49	2081-11-22 11:05:38	 Nc	2103-07-22 14:08:27
83	93000	0	83.90	2100-07-21 07:28:44	1	1995-11-26 10:00:34
90	100000	0	74.33	2075-08-27 12:45:09		2055-03-22 07:38:24
96	106000	57	42.27	2063-02-25 02:30:59	0aSB	2050-05-19 15:34:36
97	107000	0	79.37	\N	Fdcu0	2084-01-09 13:29:49
103	113000	25	7.65	1987-09-25 19:00:48	Ln	2104-08-25 04:40:39
106	116000	0	64.43	2066-04-23 07:53:09	\N	2001-03-11 15:29:51
114	124000	45	-61.88	2106-05-17 05:49:42	$	2010-08-12 11:27:56
116	126000	\N	-70.100	2049-12-28 00:11:16	p	2096-05-23 06:24:36
120	130000	0	-97.90	1976-04-18 01:43:49		2047-03-12 15:03:52
124	134000	\N	89.54	2106-07-19 00:42:13		2077-10-26 02:55:32
\.


--
-- Data for Name: t4; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.t4 (vkey, pkey, c21, c22) FROM stdin;
8	18000	1987-05-16 08:33:23	E?,y
10	20000	\N	}T
14	24000	\N	aEt
16	26000	1997-05-22 18:35:33	Q$#a
27	37000	2005-08-14 04:47:48	*G!
35	45000	2105-03-07 00:41:39	u
43	53000	1986-09-17 02:46:45	2e
46	56000	2009-12-16 04:02:19	\N
52	62000	2094-03-11 00:18:38	n
58	68000	2011-05-21 07:02:20	\N
61	71000	2007-01-08 01:29:27	 
62	72000	2069-12-13 00:42:51	
64	74000	2036-06-04 13:12:22	X
66	76000	2098-05-15 07:55:09	`xNAS
68	78000	2084-10-04 10:34:39	k
70	80000	2060-10-16 23:56:02	\N
76	86000	1990-10-11 06:17:45	,
85	95000	1983-06-28 03:14:44	G
92	102000	2098-02-25 17:23:25	#]L*X
94	104000	1990-09-10 21:08:23	C
107	117000	1982-08-23 15:41:58	dOWIn
108	118000	2076-08-23 02:53:20	
109	119000	2033-03-17 16:48:42	fli
115	125000	2071-10-19 05:23:12	xy,
125	135000	2098-12-15 22:40:42	IQ@4
\.


--
-- Name: t0 t0_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t0
    ADD CONSTRAINT t0_pkey PRIMARY KEY (c0);


--
-- Name: t1 t1_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t1
    ADD CONSTRAINT t1_pkey PRIMARY KEY (c4);


--
-- Name: t2 t2_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t2
    ADD CONSTRAINT t2_pkey PRIMARY KEY (vkey);


--
-- Name: t3 t3_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t3
    ADD CONSTRAINT t3_pkey PRIMARY KEY (c17);


--
-- Name: t4 t4_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.t4
    ADD CONSTRAINT t4_pkey PRIMARY KEY (pkey);


--
-- Name: i0; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i0 ON public.t1 USING btree (c8, c6, c9);


--
-- Name: i1; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i1 ON public.t4 USING btree (c22, c21);


--
-- Name: i10; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i10 ON public.t2 USING btree (c11 DESC, c10, c13);


--
-- Name: i2; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i2 ON public.t2 USING btree (c12);


--
-- Name: i3; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i3 ON public.t3 USING btree (c19, c16, vkey, c17);


--
-- Name: i4; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i4 ON public.t4 USING btree (pkey, vkey);


--
-- Name: i5; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i5 ON public.t1 USING btree (c8 DESC, c4, pkey DESC);


--
-- Name: i6; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i6 ON public.t4 USING btree (c21, c22, pkey);


--
-- Name: i7; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i7 ON public.t0 USING btree (c2 DESC, pkey DESC, vkey, c0);


--
-- Name: i8; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX i8 ON public.t1 USING btree (c8, c9, vkey DESC, c6, pkey DESC);


--
-- Name: i9; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX i9 ON public.t0 USING btree (c0 DESC, c2);


--
-- PostgreSQL database dump complete
--

\unrestrict hpt0FeL8VqbacJ5XrcOzEKQk3600i3TBc63tOgnusbdxN8LgmfTVWBx46xvVKk9

