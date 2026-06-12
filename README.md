<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:1F9BD4,50:2E75B6,100:16265F&height=200&section=header&text=Power%20BI%20%2B%20Azure%20MySQL&fontSize=42&fontColor=ffffff&fontAlignY=38&desc=Azure%20Database%20for%20MySQL%20integrado%20com%20Power%20BI&descAlignY=58&descSize=18" width="100%"/>

[![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?style=for-the-badge&logo=powerbi&logoColor=black)](https://powerbi.microsoft.com/)
[![Azure](https://img.shields.io/badge/Azure-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white)](https://www.mysql.com/)

[![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?style=flat-square&logo=powerbi&logoColor=black)](https://powerbi.microsoft.com/)
[![Azure](https://img.shields.io/badge/Azure-0078D4?style=flat-square&logo=microsoftazure&logoColor=white)](https://azure.microsoft.com/)
[![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=flat-square&logo=mysql&logoColor=white)](https://www.mysql.com/)
[![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?style=flat-square&logo=powershell&logoColor=white)](https://docs.microsoft.com/powershell/)
[![SQL](https://img.shields.io/badge/SQL-003B57?style=flat-square)](https://www.mysql.com/)

</div>

---

## 🎯 Sobre o Projeto

Guia completo e repositório de scripts para integrar o **Azure Database for MySQL** com **Power BI**, incluindo provisionamento de infraestrutura via Azure CLI, scripts SQL para schema e dados, views otimizadas para BI e configuração do **On-premises Data Gateway** para refresh automático de dados.

---

## 🗂️ Estrutura do Repositório

```
Power_BI_azure/
├── script_bd_company.sql              # Schema do banco azure_company
├── insercao_de_dados_e_queries_sql.sql # Inserts e queries de validação
├── create_company_constraints.sql     # Constraints e integridade referencial
├── scripts_powershell/
│   └── import_data.ps1               # Importação automatizada via PowerShell
└── README.md
```

---

## 🏗️ Arquitetura da Solução

```
┌─────────────────────────────────────────────────────────┐
│                    AZURE CLOUD                          │
│                                                         │
│   ┌──────────────────────────────┐                      │
│   │  Azure Database for MySQL    │                      │
│   │  (Flexible Server)           │                      │
│   │  Banco: azure_company        │                      │
│   └──────────────┬───────────────┘                      │
└──────────────────┼──────────────────────────────────────┘
                   │ SSL/TLS
                   ▼
    ┌──────────────────────────┐
    │  On-premises Data        │
    │  Gateway                 │
    │  (Refresh agendado)      │
    └──────────────┬───────────┘
                   │
                   ▼
    ┌──────────────────────────┐
    │  Power BI Desktop /      │
    │  Power BI Service        │
    │  (Dashboards + Relatórios)│
    └──────────────────────────┘
```

---

## 💡 Tecnologias

<div align="center">

[![My Skills](https://skillicons.dev/icons?i=azure,mysql,powershell,windows&theme=dark)](https://azure.microsoft.com/)

</div>

| Tecnologia | Versão | Uso |
|------------|--------|-----|
| Azure Database for MySQL | Flexible Server | Banco de dados em nuvem |
| Power BI Desktop | Mais recente | Criação de relatórios |
| Power BI Service | — | Publicação e refresh |
| On-premises Data Gateway | — | Conector para refresh automático |
| PowerShell | 7+ | Automação de importação |
| Azure CLI | 2.x | Provisionamento de infraestrutura |
| MySQL | 8.0 | Motor de banco de dados |

---

## ☁️ Provisionamento no Azure

<details>
<summary><strong>🔧 Criando o servidor MySQL Flexible via Azure CLI</strong></summary>

```bash
# Login no Azure
az login

# Criar grupo de recursos
az group create \
  --name rg-powerbi-company \
  --location brazilsouth

# Criar servidor MySQL Flexible
az mysql flexible-server create \
  --resource-group rg-powerbi-company \
  --name mysql-company-server \
  --location brazilsouth \
  --admin-user adminuser \
  --admin-password "SuaSenhaForte@2024" \
  --sku-name Standard_B1ms \
  --tier Burstable \
  --version 8.0

# Criar banco de dados
az mysql flexible-server db create \
  --resource-group rg-powerbi-company \
  --server-name mysql-company-server \
  --database-name azure_company

# Liberar IP para conexão
az mysql flexible-server firewall-rule create \
  --resource-group rg-powerbi-company \
  --name mysql-company-server \
  --rule-name AllowMyIP \
  --start-ip-address <seu-ip> \
  --end-ip-address <seu-ip>
```

</details>

---

## 🗄️ Banco de Dados: azure_company

<details>
<summary><strong>📐 Schema das tabelas (script_bd_company.sql)</strong></summary>

```sql
-- Departamento
CREATE TABLE Department (
    DeptID    INT          PRIMARY KEY AUTO_INCREMENT,
    DeptName  VARCHAR(100) NOT NULL,
    Location  VARCHAR(100)
);

-- Funcionário
CREATE TABLE Employee (
    EmpID      INT          PRIMARY KEY AUTO_INCREMENT,
    FirstName  VARCHAR(50)  NOT NULL,
    LastName   VARCHAR(50)  NOT NULL,
    DeptID     INT,
    HireDate   DATE,
    Salary     DECIMAL(10,2),
    ManagerID  INT,
    FOREIGN KEY (DeptID) REFERENCES Department(DeptID),
    FOREIGN KEY (ManagerID) REFERENCES Employee(EmpID)
);

-- Projeto
CREATE TABLE Project (
    ProjID    INT          PRIMARY KEY AUTO_INCREMENT,
    ProjName  VARCHAR(100) NOT NULL,
    StartDate DATE,
    EndDate   DATE,
    Budget    DECIMAL(15,2)
);

-- Alocação (N:N Funcionário × Projeto)
CREATE TABLE Allocation (
    EmpID  INT,
    ProjID INT,
    Hours  DECIMAL(6,2),
    PRIMARY KEY (EmpID, ProjID),
    FOREIGN KEY (EmpID)  REFERENCES Employee(EmpID),
    FOREIGN KEY (ProjID) REFERENCES Project(ProjID)
);
```

</details>

<details>
<summary><strong>📊 Views para Power BI</strong></summary>

```sql
-- View: Resumo por departamento
CREATE VIEW vw_dept_summary AS
SELECT
    d.DeptName,
    COUNT(e.EmpID)       AS total_funcionarios,
    AVG(e.Salary)        AS salario_medio,
    SUM(e.Salary)        AS folha_total
FROM Department d
LEFT JOIN Employee e ON e.DeptID = d.DeptID
GROUP BY d.DeptName;

-- View: Carga de trabalho por projeto
CREATE VIEW vw_project_hours AS
SELECT
    p.ProjName,
    p.StartDate,
    p.EndDate,
    p.Budget,
    COUNT(a.EmpID)   AS qtd_alocados,
    SUM(a.Hours)     AS horas_totais
FROM Project p
LEFT JOIN Allocation a ON a.ProjID = p.ProjID
GROUP BY p.ProjID;
```

</details>

---

## ⚡ Automação com PowerShell

<details>
<summary><strong>🖥️ Script de importação automatizada</strong></summary>

```powershell
# import_data.ps1
param(
    [string]$ServerName = "mysql-company-server.mysql.database.azure.com",
    [string]$Database   = "azure_company",
    [string]$User       = "adminuser",
    [string]$SqlFile    = ".\insercao_de_dados_e_queries_sql.sql"
)

$password = Read-Host "Senha do banco" -AsSecureString
$pwd = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($password)
)

Write-Host "Conectando a $ServerName/$Database..."
mysql --host=$ServerName `
      --user=$User `
      --password=$pwd `
      --ssl-mode=REQUIRED `
      $Database < $SqlFile

Write-Host "Importação concluída!" -ForegroundColor Green
```

</details>

---

## 🔗 Configurando o On-premises Data Gateway

```
1. Baixe o gateway em: https://aka.ms/opdg
2. Instale no servidor/máquina com acesso ao MySQL
3. No Power BI Service → Configurações → Gerenciar gateways
4. Adicione a conexão MySQL com as credenciais do Azure
5. Configure refresh agendado no dataset publicado
6. Certifique-se que o driver MySQL ODBC está instalado:
   https://dev.mysql.com/downloads/connector/odbc/
```

---

## 🚀 Conectando Power BI ao Azure MySQL

```
Power BI Desktop → Obter Dados → MySQL Database
  Servidor: mysql-company-server.mysql.database.azure.com
  Banco:    azure_company
  
Parâmetros de conexão recomendados:
  SSL Mode: Required
  Porta:    3306
  Charset:  UTF-8
```

---

## 👤 Autor

<div align="center">

**Fabio Piassi**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://linkedin.com/in/fabio-piassi)
[![GitHub](https://img.shields.io/badge/GitHub-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/fassir)

</div>

---

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:16265F,50:2E75B6,100:1F9BD4&height=120&section=footer" width="100%"/>
