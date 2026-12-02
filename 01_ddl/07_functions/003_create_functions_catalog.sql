CREATE FUNCTION catalog.normalize_product_name(product_name TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE
AS $function$
    SELECT btrim(regexp_replace(
        lower(regexp_replace(normalize(product_name, NFD), U&'[\0300-\036F]', '', 'g') COLLATE "C"),
        U&'[[:space:]\00A0\1680\2000-\200A\2028\2029\202F\205F\3000]+', ' ', 'g'
    ));
$function$;
