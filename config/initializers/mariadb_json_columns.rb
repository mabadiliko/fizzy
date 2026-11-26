# MariaDB stores JSON as LONGTEXT with a json_valid() check, and reports the
# column as longtext. Report it as json, as MySQL does, so that store_accessor,
# fixtures and the schema dumper treat it as JSON.
module MariadbJsonColumns
  private
    def column_definitions(table_name)
      fields = super
      mariadb? ? mark_json_fields(table_name, fields) : fields
    end

    def fetch_column_definitions(tables)
      definitions = super
      if mariadb?
        definitions.each { |table, fields| mark_json_fields(table, fields) }
      end
      definitions
    end

    def mark_json_fields(table_name, fields)
      json_columns = json_valid_columns(table_name)

      if json_columns.any?
        fields.each do |field|
          field["Type"] = "json" if field["Type"] == "longtext" && json_columns.include?(field["Field"])
        end
      end

      fields
    end

    def json_valid_columns(table_name)
      query_values(<<~SQL, "SCHEMA").filter_map { |clause| clause[/\Ajson_valid\(`(.+)`\)\z/, 1] }
        SELECT check_clause FROM information_schema.check_constraints
        WHERE constraint_schema = DATABASE() AND table_name = #{quote(table_name.to_s)}
          AND check_clause LIKE 'json\\_valid(%'
      SQL
    end
end

ActiveSupport.on_load(:active_record_mysql2adapter) do
  ActiveRecord::ConnectionAdapters::AbstractMysqlAdapter.prepend(MariadbJsonColumns)
end
