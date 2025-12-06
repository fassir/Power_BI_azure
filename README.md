# Guia Azure MySQL + Power BI

## Visão Geral

Este repositório reúne tudo o que você precisa para criar uma instância Azure Database for MySQL, carregar a base de exemplo (arquivos SQL fornecidos), validar/transformar os dados e integrar com Power BI.

## Pré-requisitos

- Conta Azure com permissões (Contributor) para criar recursos.
- Cliente `mysql` instalado localmente (ou MySQL Workbench / DBeaver).
- Power BI Desktop e, para refresh no serviço, Power BI On-premises data gateway.

## Arquivos neste repositório

- `script_bd_company.sql` — cria o schema `azure_company`, tabelas e constraints.
- `insercao_de_dados_e_queries_sql.sql` — inserts e consultas de exemplo (ajustado para `use azure_company`).
- `validation_queries.sql` — consultas para validar integridade/qualidade após importação.
- `views_cleaning.sql` — views sugeridas para expor dados limpos ao BI.
- `import-sql-azure.ps1` — script PowerShell para automatizar importação (pede host/user e senha).
- `validate-import.ps1` — executa `validation_queries.sql` e grava resultados.

---

## 1) Criar instância Azure Database for MySQL (Flexible Server)

![1765059216507](image/README/1765059216507.png)

Recomendações resumidas: escolha uma região próxima aos usuários, versão MySQL 8.0, habilite SSL, configure backup (PITR) e restrinja o acesso por firewall/VNet.

Exemplo (Azure CLI):

```powershell
az login
az group create --name rg-powerbi-mysql --location brazilsouth

az mysql flexible-server create `
  --resource-group rg-powerbi-mysql `
  --name mypowerbimysql01 `
  --location brazilsouth `
  --sku-name GP_Gen5_2 `
  --tier GeneralPurpose `
  --storage-size 50 `
  --version 8.0 `
  --administrator-login adminuser `
  --administrator-login-password "<SENHA_COMPLEXA>" `
  --backup-retention 7 `
  --public-access 0.0.0.0-0.0.0.0
```

Criar regra de firewall (exemplo):

```powershell
az mysql flexible-server firewall-rule create --resource-group rg-powerbi-mysql --name mypowerbimysql01 --rule-name allow_gateway --start-ip-address 203.0.113.10 --end-ip-address 203.0.113.10
```

Observação: em produção prefira VNet/Private Link e políticas de acesso mínimo.


Outra alternativa é usar o DBeaver ou outros workbenchs que podem se conectar ao Mysql. Para o DBeaver, selecione a opção de se conectar a um servidor mysql e insira os dados do azure criados

![1765059995690](image/README/1765059995690.png)

---

## 2) Criar o banco e carregar a base (usar os arquivos `.sql` enviados)

Use os dois arquivos SQL do repositório para criar schema/tabelas e popular dados:

1. `script_bd_company.sql` — cria o schema `azure_company` e todas as tabelas/constraints.
2. `insercao_de_dados_e_queries_sql.sql` — popula as tabelas com dados de exemplo. (O arquivo foi ajustado no repositório para `use azure_company`.)

Execução (cliente `mysql`):

```powershell
Set-Location -Path 'd:\codes\Power_BI_azure'

mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < script_bd_company.sql
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < insercao_de_dados_e_queries_sql.sql
```

Alternativa: use `import-sql-azure.ps1` para automatizar a importação (pede senha de forma interativa).

Verificações rápidas pós-import:

```sql
USE azure_company;
SHOW TABLES;
SELECT COUNT(*) FROM employee;
SELECT COUNT(*) FROM project;
```

---

## 3) Scripts auxiliares e validação

Arquivos auxiliares disponíveis:

- `import-sql-azure.ps1` — importa `script_bd_company.sql` e `insercao_de_dados_e_queries_sql.sql`.
- `validate-import.ps1` — executa `validation_queries.sql` e grava a saída em texto.
- `validation_queries.sql` — checagens (contagens, nulos, duplicidades, órfãos de FK, valores fora de domínio).
- `views_cleaning.sql` — views que expõem dados limpos (`vw_employee_clean`, `vw_project_hours`, `vw_dependents`).

Fluxo sugerido:

```powershell
Set-Location -Path 'd:\codes\Power_BI_azure'
.\import-sql-azure.ps1 -Server '<SEU_SERVIDOR>.mysql.database.azure.com' -User '<ADMINUSER>@<SEU_SERVIDOR>'
.\validate-import.ps1 -Server '<SEU_SERVIDOR>.mysql.database.azure.com' -User '<ADMINUSER>@<SEU_SERVIDOR>' -OutFile 'validation_results.txt'
```

Revise `validation_results.txt` e corrija problemas por UPDATEs, views ou pipeline de ingestão.

---

## 4) Verificações rápidas e checagens iniciais

Exemplos de queries para inspeção imediata:

```sql
-- contagens e nulos
SELECT COUNT(*) AS total, SUM(Salary IS NULL) AS salary_nulls FROM employee;

-- duplicidades em chaves
SELECT Ssn, COUNT(*) AS cnt FROM employee GROUP BY Ssn HAVING cnt > 1;

-- órfãos de FK (empregados sem departamento válido)
SELECT e.Ssn, e.Fname, e.Lname FROM employee e LEFT JOIN departament d ON e.Dno = d.Dnumber WHERE d.Dnumber IS NULL;
```

---

## 5) Integração com Power BI (Gateway e modo de conexão)

No Power BI Desktop: `Get Data` → `MySQL database` → servidor `<SEU_SERVIDOR>.mysql.database.azure.com` → database `azure_company`.

Para agendamento de refresh no Power BI Service, instale e registre o Power BI On-premises data gateway e adicione um data source `MySQL` apontando para o servidor/DB.

Configuração resumida do Gateway:

1. Instale o gateway (modo padrão) no host que terá conectividade com o servidor MySQL.
2. Registre o gateway com sua conta do Power BI Service.
3. Em `Manage gateways` adicione um data source do tipo `MySQL` e teste a conexão.
4. No dataset publicado, em `Settings` → `Gateway connection`, selecione o gateway e configure credenciais e agendamento de refresh.

Observação: para DirectQuery o gateway é necessário para consultas do serviço.

---

## 6) Power Query — transformações no Power BI Desktop

Passos recomendados no Editor de Consultas (Power Query):

1. Remover colunas desnecessárias.
2. Filtrar linhas inválidas (ex.: Salary <= 0).
3. Ajustar tipos (`Date`, `Decimal Number`, `Text`).
4. Tratar nulos (`Replace Values`, `Fill Down/Up`).
5. Remover duplicados (por chave natural, ex.: `Ssn`).
6. Normalizar texto (`Trim`, `Clean`, `Lowercase`).
7. Criar colunas calculadas (nome completo, idade).

Guarde os passos no Applied Steps para auditoria.

---

## 7) Diretrizes detalhadas de transformação (itens 1–16)

As diretrizes completas (1–16) estão descritas abaixo com exemplos SQL e instruções equivalentes em Power Query — use-as como checklist durante a preparação dos dados para BI.

1) Verificar cabeçalhos e tipos de dados

- SQL: `DESCRIBE employee;` e `SELECT * FROM employee LIMIT 5;`
- Power Query: ajuste `Data Type` conforme necessidade.

2) Ajustar valores monetários para tipo numérico preciso

- SQL: `ALTER TABLE employee MODIFY Salary DOUBLE;` (ou mantenha `DECIMAL` para precisão exata)
- Power Query: defina `Salary` como `Decimal Number`.

3) Verificar nulos e avaliar remoção/preenchimento

- SQL: `SELECT SUM(Salary IS NULL) AS salary_nulls, SUM(Super_ssn IS NULL) AS super_nulls FROM employee;`

4) Employees com `Super_ssn IS NULL` podem ser gerentes — verifique

- SQL: listar empregados sem `Super_ssn` e verificar se são `Mgr_ssn` na tabela `departament`.

5) Verificar departamentos sem gerente

- SQL: `SELECT * FROM departament WHERE Mgr_ssn IS NULL OR Mgr_ssn = '';`

6) Se houver departamento sem gerente, preencher lacunas (quando dados disponíveis)

- SQL (exemplo): `UPDATE departament SET Mgr_ssn = '123456789' WHERE Dnumber = 2;`

7) Verificar horas dos projetos (`works_on`)

- SQL: checar horas negativas e somatório por empregado — `SELECT Essn, SUM(Hours) FROM works_on GROUP BY Essn HAVING SUM(Hours) > 40;`

8) Separar colunas complexas (ex.: `Address`)

- Power Query: `Split Column` por delimitador (`-`) para criar `Street`, `City`, `State`.

9) Mesclar `employee` e `departament` (base `employee`) para incluir nome do departamento

- SQL: `LEFT JOIN` para preservar todos os funcionários mesmo sem departamento.

10) Eliminar colunas desnecessárias após mescla

- Remova `Minit`, colunas duplicadas e qualquer metadado irrelevante.

11) Obter nomes dos gerentes (self-join em `employee`) e criar view

- SQL: view `vw_employee_with_manager` (exemplo no README / views_cleaning.sql).

12) Mesclar `Fname` + `Lname` em `full_name` (SQL `CONCAT`, Power Query `Merge Columns`).
13) Mesclar departamento + localização em chave única

- SQL: `vw_department_location` cria `Dname - Dlocation` como chave composta.

14) Por que usar mesclar e não atribuir

- Mesclar enriquece o conjunto base sem sobrescrever ou destruir registros. É não-destrutivo e permite escolher o tipo de join apropriado.

15) Agrupar para saber quantos colaboradores existem por gerente

- SQL: `SELECT Super_ssn, COUNT(*) FROM employee GROUP BY Super_ssn;`

16) Eliminar colunas que não serão usadas no relatório

- Remova colunas sensíveis ou irrelevantes no ETL/Power Query ou ao criar views.

---

## 8) Queries de validação (exemplos rápidos)

Veja `validation_queries.sql` para o conjunto completo de checagens: contagens, nulos, duplicidades, órfãos de FK, valores fora de domínio.

---

## 9) Próximos passos

1. Rodar importação com `import-sql-azure.ps1` ou manualmente via `mysql`.
2. Rodar `validate-import.ps1` e revisar `validation_results.txt`.
3. Aplicar `views_cleaning.sql` se desejar expor visões limpas.
4. Desenvolver relatórios no Power BI usando as views limpas como fonte.

---

Se quiser, faço uma revisão final de texto (proofread) e marco o README como concluído.

# Guia Azure MySQL + Power BI

## Visão Geral

Passo a passo para:

(1) criar Azure Database for MySQL;

(2) carregar base do GitHub;

(3) conectar ao Power BI;

(4) avaliar problemas de dados para transformação.

## 1. Criar instância Azure Database for MySQL (Flexible Server)

- Portal Azure: Criar recurso → "Azure Database for MySQL flexible server".

  ![1765054980069](image/README/1765054980069.png)
- Recomendações: região próxima, versão 8.0, SKU Burstable (dev) ou General Purpose (prod), armazenamento ≥20 GB, backup com PITR, SSL ativado.
- Segurança: `require_secure_transport=ON`; firewall apenas para IPs do gateway ou VNet integrada; prefira autenticação AAD ou senha forte.
- CLI (exemplo dev):

  ```powershell
  az mysql flexible-server create `
    --resource-group RG-MYSQL `
    --name mysqldb-demo-01 `
    --location brazilsouth `
    --tier Burstable --sku-name Standard_B1ms `
    --storage-size 20 `
    --version 8.0 `
    --admin-user adminuser --admin-password "SenhaForte!123" `
    --public-access 0.0.0.0-0.0.0.0
  ```

  Em seguida ajuste firewall para o IP do gateway ou ranges seguros.

## 2. Criar banco e carregar base do GitHub (usar os arquivos `.sql` enviados)

Use exatamente os dois arquivos `.sql` presentes neste repositório: `script_bd_company.sql` e `insercao_de_dados_e_queries_sql.sql`.

Resumo do fluxo recomendado:

1. Execute `script_bd_company.sql` para criar o schema/tabelas.
2. Execute `insercao_de_dados_e_queries_sql.sql` para popular as tabelas com os dados de exemplo.

Observação importante sobre schema:

- `script_bd_company.sql` cria e usa o schema `azure_company`.
- `insercao_de_dados_e_queries_sql.sql` contém `use company_constraints;` no topo. Você tem duas opções para garantir que os INSERTs funcionem:
  - Opção A (recomendada): manter o schema padrão do script de criação (`azure_company`) e alterar o `use` no arquivo de inserção para `azure_company`.
  - Opção B: criar o schema `company_constraints` no servidor antes de aplicar os INSERTs (mas isso deixa os arquivos referenciando schemas diferentes).

Comandos passo a passo (PowerShell) — opção A: ajustar o arquivo de inserção para `azure_company` e importar os dois arquivos

```powershell
# 1) (Opcional) navegar para a pasta onde estão os arquivos
Set-Location -Path 'd:\codes\Power_BI_azure'

# 2) Substituir o 'use company_constraints;' por 'use azure_company;' no arquivo de inserção
(Get-Content insercao_de_dados_e_queries_sql.sql) -replace 'use company_constraints;','use azure_company;' | Set-Content insercao_de_dados_e_queries_sql.sql

# 3) Importar script de criação (cria schema, tabelas e constraints)
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < script_bd_company.sql

# 4) Importar os dados
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < insercao_de_dados_e_queries_sql.sql
```

Comandos passo a passo (PowerShell) — opção B: criar schema `company_constraints` e importar sem alterar arquivos

```powershell
Set-Location -Path 'd:\codes\Power_BI_azure'

# 1) Criar schema company_constraints (executar em um cliente mysql conectado)
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED -e "CREATE SCHEMA IF NOT EXISTS company_constraints;"

# 2) Importar script de criação (se quiser manter também o schema azure_company)
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < script_bd_company.sql

# 3) Importar os dados (o arquivo já usa 'use company_constraints;')
mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < insercao_de_dados_e_queries_sql.sql
```

Notas sobre os comandos de `mysql`:

- Substitua `<SEU_SERVIDOR>` e `<ADMINUSER>` pelos valores reais do servidor e do administrador do Azure MySQL. Em servidores Flexible Server o usuário costuma ter o formato `adminuser@<servername>`.
- O `--password` sem valor fará com que o cliente solicite a senha interativamente (recomendado para não expor a senha em histórico).
- Mantenha `--ssl-mode=REQUIRED` para conexão segura ao Azure MySQL.

Verificações após importação (executar em cliente `mysql` conectado ao schema alvo):

```sql
USE azure_company; -- ou USE company_constraints; se tiver optado pela opção B
SHOW TABLES;
SELECT COUNT(*) FROM employee;
SELECT COUNT(*) FROM project;
SELECT e.Ssn, e.Fname, e.Lname FROM employee e
LEFT JOIN departament d ON e.Dno = d.Dnumber
WHERE d.Dnumber IS NULL;
```

Se quiser, eu posso aplicar automaticamente a substituição do `use` no arquivo `insercao_de_dados_e_queries_sql.sql` aqui no repositório (opção A). Deseja que eu faça isso agora?

## 3. Integrar Power BI ao MySQL no Azure

- Escolha o gateway:
  - Gateway Pessoal: desenvolvimento.
  - Gateway Padrão: produção/refresh agendado.
- Rede: libere o IP do gateway no firewall do MySQL ou use VNet + Data Gateway VNet.
- Power BI Desktop: Obter Dados → MySQL → servidor `mysqldb-demo-01.mysql.database.azure.com`, banco `meu_db`, SSL habilitado.
- Autenticação: usuário/senha ou Azure AD (se configurado).
- Modo de conexão: Import (cache e refresh) ou DirectQuery (tempo real, mais latência).
- No serviço Power BI: publique, vincule ao gateway, configure credenciais/SSL e agende refresh (se Import).

## 4. Verificar problemas e preparar transformação de dados

- Qualidade:
  - Nulos inesperados, duplicidades, chaves primárias, ranges inválidos, datas fora de intervalo, encoding.
  - Exemplo de checagens:
    ```sql
    -- contagem e nulos
    SELECT COUNT(*) AS total, SUM(col IS NULL) AS nulos_col FROM tabela;

    -- duplicidades de chave candidata
    SELECT col_chave, COUNT(*)
    FROM tabela
    ```

## Arquivos auxiliares incluídos

Este repositório agora inclui scripts auxiliares para validar e limpar os dados antes de usar no Power BI:

- `validation_queries.sql` — conjunto de consultas para validar contagens, nulos, duplicidades e orfãos de FK.
- `views_cleaning.sql` — views SQL sugeridas para normalizar/limpar dados e oferecer uma camada estável para o BI.
- `import-sql-azure.ps1` — script PowerShell que automatiza a importação dos dois arquivos SQL (`script_bd_company.sql` e `insercao_de_dados_e_queries_sql.sql`) para o Azure MySQL (pede host/user e senha).
- `validate-import.ps1` — script PowerShell que executa `validation_queries.sql` no servidor e salva os resultados em arquivo.

As instruções abaixo mostram como usar esses auxiliares.

### Usar os scripts auxiliares (fluxo recomendado)

1) Verifique/edite `views_cleaning.sql` se quiser ajustes nas regras de limpeza.
2) Execute `import-sql-azure.ps1` para importar a criação de schema e os dados (o script pedirá host, usuário e senha):

```powershell
Set-Location -Path 'd:\codes\Power_BI_azure'
.\import-sql-azure.ps1 -Server '<SEU_SERVIDOR>.mysql.database.azure.com' -User '<ADMINUSER>@<SEU_SERVIDOR>'
```

3) Opcional: aplique as views de limpeza (no cliente `mysql` conectado ao schema `azure_company`):

```sql
SOURCE views_cleaning.sql;
```

4) Execute validações com `validate-import.ps1`:

```powershell
.\validate-import.ps1 -Server '<SEU_SERVIDOR>.mysql.database.azure.com' -User '<ADMINUSER>@<SEU_SERVIDOR>' -OutFile 'validation_results.txt'
```

5) Revise `validation_results.txt` e corrija problemas conforme necessário. As correções podem ser aplicadas criando novas views, atualizando registros (UPDATE) ou ajustando scripts de ETL.

--

## 5. Detalhar criação da instância Azure (comandos `az`)

Os passos abaixo mostram um exemplo completo usando `az` CLI para criar um resource group, uma instância Flexible Server, e uma regra de firewall. Ajuste nomes, região e SKU conforme sua necessidade.

1) Login e criação do resource group:

```powershell
az login
az group create --name rg-powerbi-mysql --location brazilsouth
```

2) Criar a instância Flexible Server (exemplo gen-purpose dev):

```powershell
az mysql flexible-server create `
  --resource-group rg-powerbi-mysql `
  --name mypowerbimysql01 `
  --location brazilsouth `
  --sku-name GP_Gen5_2 `
  --tier GeneralPurpose `
  --storage-size 50 `
  --version 8.0 `
  --administrator-login adminuser `
  --administrator-login-password "<SENHA_COMPLEXA>" `
  --backup-retention 7 `
  --public-access 0.0.0.0-0.0.0.0
```

Observações:

- Para produção, escolha `--sku-name` e `--tier` adequados (GP/MemoryOptimized) e `--storage-size` conforme IOPS/retention.
- `--public-access` pode ser ajustado para permitir apenas o seu IP (ex.: `--public-access 203.0.113.4`) ou `0.0.0.0-0.0.0.0` para abrir (não recomendado).

3) Criar regra de firewall para o IP do seu Power BI Gateway (exemplo):

```powershell
az mysql flexible-server firewall-rule create --resource-group rg-powerbi-mysql --name mypowerbimysql01 --rule-name allow_gateway --start-ip-address 203.0.113.10 --end-ip-address 203.0.113.10
```

4) (Opcional) Para integração via VNet (privada) consulte a documentação Azure — exige configuração de sub-rede e opções Private DNS.

--

## 6. Instruções do Power BI Gateway (instalar e configurar)

1) Baixe e instale o Power BI On-premises data gateway (modo Padrão) a partir do site da Microsoft.
2) Durante a instalação, autentique com sua conta do Power BI Service (organizational account).
3) No Power BI Service (app.powerbi.com) vá em `Manage gateways` → `Add data source`.

- Tipo: `MySQL`.
- Servidor: `<SEU_SERVIDOR>.mysql.database.azure.com` (ou IP se estiver em VNet)
- Database: `azure_company` (ou `company_constraints` se escolheu a opção B)
- Authentication: `Basic` (usuário/senha) ou `OAuth2`/Azure AD se configurado.
- Test connection e salve.

4) No dataset publicado, em `Settings` → `Datasets` → `Gateway connection` selecione o gateway e configure credenciais, depois agende `Refresh` (se usar Import).

Notas:

- Se usar DirectQuery, o gateway é necessário somente para consultas do serviço Power BI.
- Prefira usar VNet + Private Link para restrição total de tráfego em produção.

--

## 7. Power Query — passos concretos de transformação (Power BI Desktop)

No Power BI Desktop, após conectar ao banco MySQL (Import ou DirectQuery), abra o Editor de Consultas (Power Query) e execute os passos abaixo, em ordem:

1) Remover colunas desnecessárias: selecione colunas e `Remove Columns`.
2) Filtrar linhas inválidas: aplique filtros para remover registros óbvios (ex.: Salary <= 0).
3) Alterar tipo de dados: para cada coluna aplique `Data Type` correto (Date, Decimal, Text).
4) Tratar nulos: `Replace Values` ou `Fill Down/Up` conforme regra; para chaves FK nulas, considere `Replace Null` por valor padrão ou excluir dependendo da regra de negócio.
5) Remover duplicados: `Remove Duplicates` nas colunas que definem unicidade (ex.: Ssn para `employee`).
6) Normalizar texto/encoding: `Transform` → `Format` → `Trim`/`Clean` e `Lowercase`/`Uppercase` conforme padrão.
7) Criar colunas calculadas: `Add Column` → `Custom Column` para concatenar nomes (`Fname & " " & Lname`) ou calcular idade a partir de `Bdate`.
8) Validar e aplicar: `Close & Apply` e verificar se os relatórios funcionam corretamente.

Dica: mantenha os passos no Power Query (applied steps) limpos e nomeados para facilitar auditoria.

--

## Diretrizes para transformação dos dados

Abaixo estão as diretrizes passo a passo solicitadas (1–16). Inclui exemplos em SQL e instruções equivalentes em Power Query quando aplicável.

1) Verifique os cabeçalhos e tipos de dados

- SQL: use `DESCRIBE employee;` e `SELECT * FROM employee LIMIT 5;` para inspecionar tipos e amostras.
- Power Query: abra `Transform Data` → verifique `Applied Steps` e ajuste `Data Type` em cada coluna.

2) Modifique os valores monetários para o tipo double preciso

- SQL (MySQL): se quiser converter permanentemente a coluna `Salary` para `DOUBLE`:

  ```sql
  ALTER TABLE employee MODIFY Salary DOUBLE;
  ```

  Observação: faça backup antes; `DECIMAL` tem precisão decimal garantida — `DOUBLE` é de ponto flutuante e pode introduzir pequenas imprecisões. Para análises no Power BI, preferível usar `Decimal Number` no Power Query.
- Power Query: selecione `Salary` → `Data Type` → `Decimal Number`.

3) Verifique a existência dos nulos e analise a remoção

- SQL: contar nulos por coluna crítica:
  ```sql
  SELECT SUM(Salary IS NULL) AS salary_nulls, SUM(Super_ssn IS NULL) AS super_nulls FROM employee;
  ```
- Power Query: `Transform` → `Replace Values` ou `Filter Rows` para identificar nulos; decidir entre preencher ou remover baseado na política de negócio.

4) Os employees com nulos em Super_ssn podem ser os gerentes. Verifique se há algum colaborador sem gerente

- SQL: identificar colaboradores sem gerente e verificar se aparecem como gerente em `departament`:
  ```sql
  SELECT e.Ssn, CONCAT(e.Fname,' ',e.Lname) AS employee_name
  FROM employee e
  WHERE e.Super_ssn IS NULL;

  -- verificar se esses Ssn aparecem como Mgr_ssn
  SELECT e.Ssn, CONCAT(e.Fname,' ',e.Lname) AS name, d.Dnumber
  FROM employee e
  JOIN departament d ON e.Ssn = d.Mgr_ssn;
  ```
- Interpretação: se um empregado com `Super_ssn IS NULL` aparece em `departament.Mgr_ssn`, provavelmente é um gerente.

5) Verifique se há algum departamento sem gerente

- SQL:
  ```sql
  SELECT * FROM departament WHERE Mgr_ssn IS NULL OR Mgr_ssn = '';
  ```

6) Se houver departamento sem gerente, suponha que você possui os dados e preencha as lacunas

- SQL (exemplo de atualização quando souber o Ssn do gerente):
  ```sql
  UPDATE departament SET Mgr_ssn = '123456789' WHERE Dnumber = 2;
  ```
- Alternativa: criar uma view temporária ou usar Power Query para preencher com valores padrão até que dados definitivos sejam fornecidos.

7) Verifique o número de horas dos projetos

- Regras comuns: horas não-negativas; verificar somatório por empregado (ex.: não exceder 40h semanais se for regra de negócio)
- SQL:
  ```sql
  -- horas negativas ou inválidas
  SELECT * FROM works_on WHERE Hours < 0 OR Hours IS NULL;

  -- total de horas por empregado
  SELECT Essn, SUM(Hours) AS total_hours FROM works_on GROUP BY Essn HAVING total_hours > 40;
  ```

8) Separar colunas complexas

- Exemplo: `Address` contém várias partes (`street-number-city-state`). No MySQL você pode usar `SUBSTRING_INDEX`, em Power Query use `Split Column` por delimitador (ex.: '-') para criar `Street`, `City`, `State`.
- Power Query: `Transform` → `Split Column` → `By Delimiter` → escolher `-` e `Left-most`/`Each occurrence` conforme necessário.

9) Mesclar consultas `employee` e `departament` para criar uma tabela `employee` com o nome dos departamentos

- Use uma `LEFT JOIN` no SQL (base employee) para manter todos os colaboradores, mesmo sem departamento:
  ```sql
  SELECT e.Ssn, CONCAT(e.Fname,' ',e.Lname) AS employee_name, d.Dname AS department_name, e.*
  FROM employee e
  LEFT JOIN departament d ON e.Dno = d.Dnumber;
  ```
- Power Query: `Merge Queries` → selecionar `employee` como primária e `departament` como secundária → join `Left Outer` on `Dno` = `Dnumber`.

10) Neste processo elimine as colunas desnecessárias

- Depois da mescla, remova colunas duplicadas (ex.: `Dnumber` repetida), colunas intermediárias que não serão usadas (`Minit`, campos de auditoria) e mantenha apenas as necessárias para análise.

11) Realize a junção dos colaboradores e respectivos nomes dos gerentes

- SQL (query que cria a relação empregado → gerente):
  ```sql
  SELECT e.Ssn AS employee_ssn, CONCAT(e.Fname,' ',e.Lname) AS employee_name,
         m.Ssn AS manager_ssn, CONCAT(m.Fname,' ',m.Lname) AS manager_name
  FROM employee e
  LEFT JOIN employee m ON e.Super_ssn = m.Ssn;
  ```
- Inclua essa query no README como exemplo e/ou crie uma view `vw_employee_with_manager`:
  ```sql
  CREATE OR REPLACE VIEW vw_employee_with_manager AS
  SELECT e.Ssn AS employee_ssn, CONCAT(e.Fname,' ',e.Lname) AS employee_name,
         m.Ssn AS manager_ssn, CONCAT(m.Fname,' ',m.Lname) AS manager_name
  FROM employee e
  LEFT JOIN employee m ON e.Super_ssn = m.Ssn;
  ```

12) Mescle as colunas de Nome e Sobrenome para ter apenas uma coluna definindo os nomes dos colaboradores

- SQL: `CONCAT(Fname,' ',Lname) AS full_name` (exemplo acima). No Power Query: `Add Column` → `Merge Columns` ou `Custom Column` com `Text.Combine`.

13) Mescle os nomes de departamentos e localização

- Para garantir unicidade da combinação departamento-local, crie uma coluna composta em `dept_locations` ou em uma view:
  ```sql
  CREATE OR REPLACE VIEW vw_department_location AS
  SELECT d.Dnumber, CONCAT(d.Dname, ' - ', l.Dlocation) AS dept_location
  FROM departament d
  JOIN dept_locations l ON d.Dnumber = l.Dnumber;
  ```
- Isso gera chaves naturalizadas úteis para a futura modelagem em estrela.

14) Explique por que, neste caso, podemos apenas utilizar o mesclar e não o atribuir

- "Mesclar" (merge/join) é o processo de enriquecer uma tabela com colunas de outra tabela com base em uma chave relacional — é não destrutivo e preserva o conjunto base (employee). "Atribuir" soaria como sobrescrever dados ou duplicar registros. Neste contexto, mesclar é apropriado porque queremos adicionar atributos (nome do departamento, nome do gerente) ao conjunto principal sem alterar a fonte original ou perder registros que não possuam correspondência. Além disso, merge permite escolher o tipo de join (Left/Inner/Right) conforme a regra de negócio para manter ou descartar registros sem correspondência.

15) Agrupe os dados a fim de saber quantos colaboradores existem por gerente

- SQL:
  ```sql
  SELECT e.Super_ssn AS manager_ssn, CONCAT(m.Fname,' ',m.Lname) AS manager_name, COUNT(*) AS reports
  FROM employee e
  LEFT JOIN employee m ON e.Super_ssn = m.Ssn
  GROUP BY e.Super_ssn;
  ```
- Power Query: `Group By` na coluna `manager_ssn` e contar linhas.

16) Elimine as colunas desnecessárias, que não serão usadas no relatório, de cada tabela

- Identifique colunas de auditoria, campos com dados sensíveis ou que não agregam valor analítico e remova-as do conjunto final (no Power Query `Remove Columns`, ou usando `SELECT ...` no SQL ao criar views finais).

--

Inclua as queries exemplo acima diretamente no README ou em um arquivo `views_cleaning.sql` (já incluído) para referência e execução direta.

Agora a próxima etapa é revisar (proofread) o README final e aplicar pequenas correções de formatação. Quer que eu conclua a revisão final e marque o TODO final como completo?

--

## 8. Queries de validação (exemplos rápidos)

Veja `validation_queries.sql` no repositório para um conjunto completo. Principais checagens:

- Contagens por tabela
- Registros com colunas obrigatórias nulas
- Duplicidades em chaves candidatas
- Registros órfãos (FKs sem correspondente)
- Valores fora de domínio (ex.: Salary < 2000 conforme `CHECK` do schema)

--

## 9. Próximos passos e checklist final

- Configurar e testar o Gateway no Power BI Service e publicar o relatório.

## Conteúdo dos arquivos SQL incluídos neste repositório

O repositório contém dois arquivos SQL principais usados para criar e popular a base de exemplo:

- `script_bd_company.sql` — cria o schema (base), tabelas e constraints.
- `insercao_de_dados_e_queries_sql.sql` — contém instruções `INSERT` com dados de exemplo e várias consultas SQL de exemplo.

Resumo do schema (definido em `script_bd_company.sql`):

- Schema criado: `azure_company` (o script faz `create schema if not exists azure_company;` e `use azure_company;`).
- Tabelas principais:
  - `employee`: colunas principais `Fname`, `Minit`, `Lname`, `Ssn` (PK), `Bdate`, `Address`, `Sex`, `Salary`, `Super_ssn`, `Dno`.
    - `Salary` tem `CHECK (Salary > 2000.0)`.
    - `Ssn` é chave primária e `Super_ssn` é FK auto-referenciada para `employee(Ssn)` com `ON DELETE SET NULL` e `ON UPDATE CASCADE`.
  - `departament` (observação: o nome no script é `departament`): colunas `Dname`, `Dnumber` (PK), `Mgr_ssn`, `Mgr_start_date`, `Dept_create_date`.
    - `CHECK (Dept_create_date < Mgr_start_date)` e FK `Mgr_ssn` para `employee(Ssn)`.
  - `dept_locations`: associa `Dnumber` e `Dlocation` (PK composta) e FK para `departament(Dnumber)`.
  - `project`: colunas `Pname`, `Pnumber` (PK), `Plocation`, `Dnum` (FK para `departament(Dnumber)`).
  - `works_on`: tabela de relacionamento entre `employee` e `project` com PK composta `(Essn, Pno)` e FKs para `employee(Ssn)` e `project(Pnumber)`.
  - `dependent`: tabela com PK composta `(Essn, Dependent_name)` e FK para `employee(Ssn)`.

Observações importantes sobre nomes e constraints:

- O script usa `departament` (sem a letra "e" antes do "ment") — mantenha o mesmo nome para consistência.
- As constraints e foreign keys são adicionadas/ajustadas com `ALTER TABLE` no próprio script; o comportamento de `ON DELETE`/`ON UPDATE` está documentado nas declarações.

Conteúdo e discrepância observada nos arquivos SQL:

- `insercao_de_dados_e_queries_sql.sql` começa com `use company_constraints;` e em seguida insere dados nas tabelas (`employee`, `dependent`, `departament`, `dept_locations`, `project`, `works_on`).
- `script_bd_company.sql` cria e usa o schema `azure_company` (não `company_constraints`). Isso causa uma incompatibilidade: se você importar os inserts sem ajustar o schema, os `INSERT` tentarão usar `company_constraints` que pode não existir.

Recomendações para alinhar os arquivos antes da importação:

- Opção A (recomendado): modificar `insercao_de_dados_e_queries_sql.sql` para usar `azure_company` em vez de `company_constraints` — assim ambos os scripts ficam no mesmo schema.
  - Em PowerShell (exemplo local), execute no diretório dos arquivos:
    ```powershell
    (Get-Content insercao_de_dados_e_queries_sql.sql) -replace 'use company_constraints;','use azure_company;' | Set-Content insercao_de_dados_e_queries_sql.sql
    ```
- Opção B: criar o schema `company_constraints` no MySQL antes de executar os inserts (menos recomendado porque difere do script original):
  ```sql
  CREATE SCHEMA IF NOT EXISTS company_constraints;
  ```

Instruções para importar os scripts no Azure Database for MySQL (Flexible Server)

1) Transfira os arquivos para a máquina que tem o cliente `mysql` (sua máquina local ou uma VM que tenha conectividade com o servidor Azure).
2) Conectando e executando via PowerShell (exemplos):

- Importar apenas o script de criação do schema/tabelas:

  ```powershell
  mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < script_bd_company.sql
  ```
- Ajuste o `use` nos inserts (conforme a recomendação acima) e depois importe os dados:

  ```powershell
  mysql --host=<SEU_SERVIDOR>.mysql.database.azure.com --user=<ADMINUSER>@<SEU_SERVIDOR> --password --ssl-mode=REQUIRED < insercao_de_dados_e_queries_sql.sql
  ```

  Observações sobre o usuário: para servidores Flexible Server, o formato do usuário muitas vezes é `adminuser@<servername>`; substitua `<ADMINUSER>` e `<SEU_SERVIDOR>` pelos valores reais.

3) Alternativa usando um cliente GUI (MySQL Workbench, DBeaver):

- Conecte com SSL habilitado e execute `script_bd_company.sql` seguido por `insercao_de_dados_e_queries_sql.sql` (após alinhar o schema).

Comandos úteis de verificação (após a importação):

```sql
-- listar tabelas do schema ativo
SHOW TABLES;

-- verificar algumas contagens de linhas
SELECT COUNT(*) FROM employee;
SELECT COUNT(*) FROM project;

-- checar integridade relacional (ex.: empregados sem departamento válido)
SELECT e.Ssn, e.Fname, e.Lname FROM employee e
LEFT JOIN departament d ON e.Dno = d.Dnumber
WHERE d.Dnumber IS NULL;
```
