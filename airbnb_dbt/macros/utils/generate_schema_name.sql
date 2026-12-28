-- macros/utils/generate_schema_name.sql
-- This macro overrides dbt's default schema naming behaviour. It ensures that models
-- and other resources are created directly in the custom schema specified in their
-- configuration, rather than automatically prefixing the custom schema with the target schema.
-- If no custom schema is specified, it uses the target schema defined in profiles.yml - DBT_DEFAULT

{%- macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim}}
    {%- endif -%}
{%- endmacro -%}