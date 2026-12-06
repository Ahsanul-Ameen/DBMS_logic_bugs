-- PostgreSQL master (20devel, commit 03985e1e of 5 October 2026): to_char(number, format) returns text with a
-- zero byte when the format ends in a decimal point ('.' or 'D') with no digit after it.
-- Found by the folding oracle in the 24-hour campaign (16 mismatches in 4.2 million comparisons, 3 seeds);
-- narrowed down on csa-grads on 12 October 2026. On 18.6 the value is 2031 (' 1', the point dropped, no zero
-- byte). Reported by someone else as bug #19771 on 18 October 2026 (regression from ec352b37d) and fixed on
-- master by 776df8a6d7 on 20 October 2026.
--
--   psql -X -f postgres_to_char_zero_byte.sql

SELECT version();

-- the value: three bytes 20 31 00 on master
SELECT encode(textsend(to_char(1, '9.')), 'hex') AS bytes_of_the_value,
       octet_length(to_char(1, '9.'))            AS length_in_bytes;

-- what follows from it: the value is not equal to its own output
SELECT to_char(1, '9.') = to_char(1, '9.')::cstring::text AS equals_what_is_sent_to_the_client;

-- and a row cannot be found again by the value a client was shown for it
CREATE TEMP TABLE t(c text);
INSERT INTO t VALUES (to_char(1, '9.'));
SELECT c AS shown, (SELECT count(*) FROM t AS x WHERE x.c = ' 1') AS rows_matching_what_was_shown FROM t;

-- the same for 'D', for other number types and with text before the digits
SELECT f, encode(textsend(v), 'hex') AS bytes
FROM (VALUES ('9D', to_char(1, '9D')), ('99.', to_char(12, '99.')), ('$9.', to_char(0, '$9.')),
             ('9. numeric', to_char(1::numeric, '9.')), ('9. float8', to_char(1.5::float8, '9.')),
             ('9.9 (correct)', to_char(1, '9.9'))) AS s(f, v);
