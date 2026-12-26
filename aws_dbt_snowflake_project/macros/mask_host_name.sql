{# Runs after each build, because --full-refresh recreates the table and would drop the policy. #}
{% macro mask_host_name() %}
    {% if var('apply_masking') %}
        ALTER TABLE {{ this }} MODIFY COLUMN HOST_NAME
        SET MASKING POLICY {{ this.database }}.GOVERNANCE.MASK_HOST_NAME FORCE
    {% endif %}
{% endmacro %}
