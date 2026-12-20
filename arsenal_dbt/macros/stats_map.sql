{#
    ESPN sends stats as an array of objects: [{"name": "saves", "displayValue": "2"}, ...].
    Turn it into a map, so a stat is read by name: stats['saves'].
    A stat that is missing reads as '', which toInt32OrNull / toFloat64OrNull make null.
#}
{% macro stats_map(json_column, array_key, value_key='displayValue') -%}
    mapFromArrays(
        arrayMap(s -> JSONExtractString(s, 'name'), JSONExtractArrayRaw({{ json_column }}, '{{ array_key }}')),
        arrayMap(s -> JSONExtractString(s, '{{ value_key }}'), JSONExtractArrayRaw({{ json_column }}, '{{ array_key }}'))
    )
{%- endmacro %}
