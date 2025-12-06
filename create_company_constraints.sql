-- create_company_constraints.sql
-- Cria o database `company_constraints` e views que apontam para as tabelas em `azure_company`.
-- Objetivo: permitir que scripts que começam com `use company_constraints;` funcionem sem erro.
-- Requisitos: execute este script DEPOIS de criar as tabelas e carregar os dados em `azure_company`.

CREATE DATABASE IF NOT EXISTS `company_constraints`
  DEFAULT CHARACTER SET = utf8mb4
  DEFAULT COLLATE = utf8mb4_unicode_ci;

USE `company_constraints`;

-- As views abaixo referenciam as tabelas em `azure_company`.
-- Se preferir duplicar as tabelas, crie-as separadamente no DB `company_constraints`.

DROP VIEW IF EXISTS `employee`;
CREATE OR REPLACE VIEW `employee` AS
  SELECT * FROM `azure_company`.`employee`;

DROP VIEW IF EXISTS `dependent`;
CREATE OR REPLACE VIEW `dependent` AS
  SELECT * FROM `azure_company`.`dependent`;

DROP VIEW IF EXISTS `departament`;
CREATE OR REPLACE VIEW `departament` AS
  SELECT * FROM `azure_company`.`departament`;

DROP VIEW IF EXISTS `dept_locations`;
CREATE OR REPLACE VIEW `dept_locations` AS
  SELECT * FROM `azure_company`.`dept_locations`;

DROP VIEW IF EXISTS `project`;
CREATE OR REPLACE VIEW `project` AS
  SELECT * FROM `azure_company`.`project`;

DROP VIEW IF EXISTS `works_on`;
CREATE OR REPLACE VIEW `works_on` AS
  SELECT * FROM `azure_company`.`works_on`;

-- Observação: views permitem consultas via `company_constraints.<tabela>` sem duplicar dados.
-- Execução sugerida (PowerShell):
-- 1) mysql -h <HOST> -u <USER> -p < create_tables_company.sql
-- 2) mysql -h <HOST> -u <USER> -p azure_company < insercao_de_dados_e_queries_sql.sql
-- 3) mysql -h <HOST> -u <USER> -p < create_company_constraints.sql
