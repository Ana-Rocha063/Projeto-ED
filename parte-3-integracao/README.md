# Integração de dados acadêmicos — Parte 3

Projeto prático de Engenharia de Dados. O Data Warehouse usa PostgreSQL no Amazon RDS, esquema `dw`, e rotinas Apache Hop 2.20.0. Integra a base relacional `universidade`, sua representação MongoDB e os arquivos do portal [Dados Abertos UFS — Ensino](https://dados.ufs.br/group/ensino).

## Estrutura prevista

```text
parte-3-integracao/
  hop/     # projeto Hop, metadados, 15 pipelines .hpl e workflow .hwf
  csv/     # unidades_academicas.csv, componentes_curriculares.csv, docentes.csv
           # turmas_2020.csv a turmas_2026.csv
  sql/     # scripts auxiliares fornecidos neste pacote
  docs/    # esquema estrela (PNG, SVG e fonte DOT)
  README.md
```

Este diretorio contem os 15 pipelines Apache Hop, o workflow principal, os 10 arquivos CSV, os scripts SQL auxiliares, a documentacao e o diagrama do esquema estrela. As credenciais reais nao sao disponibilizadas no repositorio por motivos de seguranca.

## Instalação e execução

1. Disponibilizar PostgreSQL 15 ou superior (a restrição `UNIQUE NULLS NOT DISTINCT` requer essa versão) e MongoDB acessível na AWS. Verificar a versão com `SHOW server_version;`.
2. No RDS, criar o database `dw_universidade` e o login `etl_user` se ainda não existirem. Definir a senha em ambiente privado, nunca no Git. Executar `sql/01_criar_dw.sql` e `sql/02_views.sql` como administrador conectado a esse database. Não é necessário recriar uma instalação existente; conferir o DDL real antes de usar os scripts de reprodução.
3. No Hop, abrir/importar o projeto cuja pasta inicial é `hop/`. Configurar `bd_fonte` (PostgreSQL `universidade`), `bd_destino` (PostgreSQL `dw_universidade`, login `etl_user`) e `mongo_fonte` (MongoDB `universidade`). Obter host, usuário e senha pelos responsáveis. Configurar a execução local. Não publicar senhas nem arquivos de conexão que as contenham.
4. Conferir os quatro caminhos CSV com `${PROJECT_HOME}/../csv/`, sendo `PROJECT_HOME` a pasta `hop/`. No pipeline de turmas, manter a expressão `turmas_202[0-6]\.csv`, UTF-8, cabeçalho, separador vírgula, aspas duplas e quebras de linha dentro de campos delimitados. Verificar que todos os sete arquivos foram encontrados.
5. Abrir `00_workflow_principal.hwf`. A ordem é 01–05 (PostgreSQL), 06–10 (MongoDB), 11–14 (CSV), 15 (integração SQL em lote), Success. A execução de cada pipeline deve terminar antes da próxima etapa, condicionada ao sucesso.
6. Executar `sql/03_validacao_dw.sql` e comparar as fontes. `sql/06_auditoria_postgresql_fonte.sql` é executado no banco fonte, não no DW. Conferir também a extração MongoDB e os registros CRUD relevantes, inclusive chaves e valores que divergem entre as fontes.
7. Para a demonstração com DW vazio, fazer backup antes. Somente com todas as fontes disponíveis e autorização, usar `sql/04_limpeza_CONTROLADA.sql` (por padrão desfaz a limpeza; ler instruções internas), executar o workflow e repetir a validação. Executar novamente o workflow sem limpar para testar ausência de duplicidades. Não limpar o banco de origem.

## Modelo e tratamento dos dados

![Esquema estrela](docs/esquema_estrela.png)

As dimensões representam departamento, disciplina, professor e semestre. A granularidade da fato é uma associação de turma, disciplina, semestre e professor. Uma turma com vários professores possui múltiplas linhas, com as métricas da turma repetidas. Para calcular matrículas globais da UFS, agrupar por identificação de turma antes de somar. Matrículas não representam alunos únicos.

- Os códigos UFS usam prefixo `UFS-`. O identificador original de componente é preservado em `codigo_original`; a chave técnica da disciplina cadastrada usa o `id_componente`. O relacionamento com turmas compara código e nome normalizados. Para correspondência ausente ou ambígua, cria-se registro auxiliar, sem inventar créditos ou departamento. Os dois códigos de departamento ausentes no cadastro recebem descrição explícita de desconhecido.
- O SIAPE da UFS é mascarado. A chave técnica de professor usa MD5 do nome normalizado; nomes históricos sem correspondência são preservados sem atributos desconhecidos. Podem existir homônimos e variantes de grafia, o que impede afirmar que a contagem equivale ao número de pessoas únicas.
- A identidade técnica das turmas UFS usa MD5 da representação JSONB dos 18 campos da staging. Duplicatas integralmente idênticas são tratadas como uma linha de origem. Alterações no conteúdo podem mudar a chave, portanto a carga foi projetada para o snapshot utilizado; não é uma estratégia completa de atualização incremental de dados mutáveis.
- As turmas sem docentes mantêm a FK de professor nula. A média, aprovados (nota >= 5) e reprovados (nota < 5) são nulos quando indisponíveis. Os CSVs da UFS não contêm notas.
- Os bancos PostgreSQL e MongoDB utilizam a chave `UNIV-` para registros compartilhados. A equivalência de chaves e atributos entre as fontes precisa ser auditada: diferenças podem ser sobrescritas conforme a ordem de execução. Não se deve afirmar cobertura integral dos CRUDs sem conferir as duas fontes e corrigir colisões relevantes.
- A integração completa preserva todos os níveis dos CSVs. `dw.v_fato_graduacao` seleciona somente disciplinas com nível G confirmado no cadastro. Disciplinas sem nível permanecem desconhecidas. O recorte não comprova o nível acadêmico das turmas UNIV nem das disciplinas auxiliares; confirmar com as fontes ou o professor se a entrega exige exclusividade de graduação na tabela física.

## Resultados de referência — 07/12/2026

| Indicador | Valor informado/validado no ambiente do grupo |
|---|---:|
| Departamentos | 240 |
| Disciplinas | 20.174 |
| Professores (chaves técnicas) | 3.580 |
| Semestres | 37 |
| Fato (associações) | 104.343 |
| Turmas distintas | 80.889 |
| Turmas UFS | 80.862 |
| Associações UFS | 104.316 |
| Matrículas UFS, origem e DW | 1.524.714 |
| Turmas UNIV | 27 |
| Turmas nível G confirmado | 72.932 |
| Turmas com nível desconhecido | 92 |

| Ano | Turmas UFS | Associações |
|---|---:|---:|
| 2020 | 11.217 | 14.553 |
| 2021 | 11.406 | 14.538 |
| 2022 | 10.673 | 13.975 |
| 2023 | 10.829 | 14.134 |
| 2024 | 11.955 | 15.458 |
| 2025 | 12.277 | 15.567 |
| 2026 | 12.505 | 16.091 |

As quantidades correspondem aos arquivos utilizados na entrega; se as fontes mudarem, reavaliar as verificações de quantidade fixa do pipeline 15. As métricas das 27 turmas PostgreSQL coincidiram com o DW. A validação de atributos de disciplinas e professores cadastrados, integridade e duplicidade foi informada sem divergências. Em 07/12/2026, foi realizado com sucesso o teste de reconstrucao do Data Warehouse a partir das tabelas de dimensao e fato vazias. A execucao completa do workflow restabeleceu as quantidades esperadas nas cinco tabelas. Foram realizados dois backups de seguranca. A comparacao integral UFS, a auditoria completa dos CRUDs, a portabilidade em outro computador e a reexecucao apos esse teste ainda nao possuem comprovacao documentada.

## Segurança e entrega

- Não enviar credenciais, arquivos `.env` reais ou metadados com senha ao repositório. Senhas ofuscadas pelo Hop também devem ser protegidas. Se já expostas, solicitar rotação aos responsáveis.
- Versionar modelos de configuração sem segredos e documentar como preencher as conexões. Verificar `git status` e revisar o conteúdo antes de publicar.
- Incluir os CSVs ou um meio confiável de obter exatamente o snapshot utilizado; conferir limites de tamanho do repositório.
- Consolidar os códigos das Partes 1 e 2 e o relatório da Parte 2 com evidências dos métodos CRUD, além dos vídeos já gravados e links conforme orientações de entrega.
- Usar `sql/05_consultas_apresentacao.sql` para demonstrar o efeito da carga e explicar o tratamento das turmas com múltiplos professores.


## Modelos de conexao

Os modelos sem credenciais estao em docs/conexoes-exemplo/.

Copiar bd_fonte.json e bd_destino.json para hop/metadata/rdbms/.
Copiar mongo_fonte.json para hop/metadata/mongodb-connection/.
Preencher as conexoes pelo Apache Hop com os dados fornecidos
privadamente pelos responsaveis e testar as tres conexoes.

Importar hop/ como projeto, com projeto pai default,
e utilizar a configuracao de execucao local.

Nao versionar os metadados preenchidos com credenciais.
A versao original dos pipelines foi testada no ambiente do grupo.
Os modelos de conexao precisam ser configurados no novo ambiente.
