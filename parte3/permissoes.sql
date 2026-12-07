-- Executar no banco universidade_dw após criar a role universidade_etl com LOGIN.
GRANT CONNECT ON DATABASE universidade_dw TO universidade_etl;
GRANT USAGE ON SCHEMA etl, dw TO universidade_etl;
GRANT SELECT, INSERT, UPDATE, DELETE ON etl.lote TO universidade_etl;
GRANT SELECT, INSERT, TRUNCATE ON ALL TABLES IN SCHEMA dw TO universidade_etl;
GRANT EXECUTE ON FUNCTION etl.carregar(uuid) TO universidade_etl;
