.pragma library

// Textos escritos em inglês no código; esta tabela cobre o português.
// Para outro idioma, acrescente uma tabela e escolha por `language`.
var portuguese = {
    "%1 of %2": "%1 de %2",
    "%1: 5h %2, week %3": "%1: 5h %2, semana %3",
    "Account %1": "Conta %1",
    "Accounts": "Contas",
    "Add account": "Adicionar conta",
    "Choose folder": "Escolher pasta",
    "Claude folder": "Pasta do Claude",
    "Claude folder:": "Pasta do Claude:",
    "Claude usage": "Consumo do Claude",
    "Claude: set up": "Claude: configurar",
    "Configure accounts": "Configurar contas",
    "Could not reach the API (%1)": "Sem conexão (%1)",
    "Extra credits: %1": "Créditos extras: %1",
    "Loading…": "Carregando…",
    "Move down": "Descer",
    "Move up": "Subir",
    "Name:": "Nome:",
    "No accounts configured. Click “Configure accounts”.": "Nenhuma conta configurada. Clique em “Configurar contas”.",
    "No login in this folder": "Sem login nesta pasta",
    "Not renewed. Open Claude for this account in a terminal.": "Não renovou. Abra o Claude desta conta no terminal.",
    "Panel tag:": "Sigla na barra:",
    "Query failed": "Erro ao consultar",
    "Refresh every (min):": "Atualizar a cada (min):",
    "Refresh now": "Atualizar agora",
    "Refreshing…": "Atualizando…",
    "Remove account": "Remover conta",
    "Renew session": "Renovar sessão",
    "Renewing…": "Renovando…",
    "Session (5h)": "Sessão (5h)",
    "Session expired": "Sessão vencida",
    "Session expired since %1": "Sessão vencida desde %1",
    "The API asked to wait": "A API pediu para esperar",
    "The API asked to wait: next try %1": "A API pediu para esperar: nova tentativa %1",
    "The API returned HTTP %1": "A API respondeu HTTP %1",
    "The script failed (check the journal)": "Falha ao rodar o script (veja o journal)",
    "Unexpected API response": "Resposta inesperada da API",
    "Updated %1": "Atualizado %1",
    "Use the same folder you set in CLAUDE_CONFIG_DIR. Folders starting with a dot are hidden in the folder picker: press Ctrl+H or type the path.": "Use a mesma pasta que vai em CLAUDE_CONFIG_DIR. Pastas começadas com ponto ficam ocultas na janela de seleção: aperte Ctrl+H ou digite o caminho.",
    "Week": "Semana",
    "Week · %1": "Semana · %1",
    "auto": "auto",
    "e.g. ~/.claude-work": "ex.: ~/.claude-trabalho",
    "resets in %1 (%2)": "renova em %1 (%2)",
    "values from %1": "valores de %1",
    "window has reset": "janela já renovou"
}

var language = String(Qt.locale().uiLanguages[0] || Qt.locale().name)
var isPortuguese = language.indexOf("pt") === 0

function tr(text) {
    var result = isPortuguese && portuguese[text] !== undefined ? portuguese[text] : text
    for (var i = 1; i < arguments.length; i++)
        result = result.replace("%" + i, arguments[i])
    return result
}
