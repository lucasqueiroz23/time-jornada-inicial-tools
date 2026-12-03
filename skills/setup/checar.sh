#!/usr/bin/env bash
# Mostra o que o plugin "jornada" ainda precisa na máquina: cópias antigas
# dos agents e das skills na pasta pessoal do Claude Code, que o setup de antes
# do plugin copiava e que agora duplicam o que o plugin entrega, e se o MCP do
# Jira está configurado. Não instala nem altera nada. O "claude mcp list"
# inicia os servidores MCP já configurados para testar a conexão, então pode
# levar alguns segundos.
#
# Saída, uma linha por item:
#   agent copia-antiga <igual|diferente> <arquivo>
#   skill copia-antiga <igual|diferente> <pasta>
#   skill aposentada <pasta>
#   mcp   <oficial|outro|faltando|erro|sem-cli> [linha do "claude mcp list"]
#
# Agents e skills sem cópia antiga não aparecem: o plugin já os entrega.
set -u

# A raiz do plugin, duas pastas acima de skills/setup/.
raiz="$(cd "$(dirname "$0")/../.." && pwd)"
destino="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

estado() {
  if diff -rq -x .DS_Store -x .skill-meta.json -x __pycache__ "$1" "$2" >/dev/null 2>&1; then
    echo igual
  else
    echo diferente
  fi
}

for agent in "$raiz"/agents/*.md; do
  [ -e "$agent" ] || continue
  nome="$(basename "$agent")"
  [ -e "$destino/agents/$nome" ] || continue
  echo "agent copia-antiga $(estado "$agent" "$destino/agents/$nome") $nome"
done

for skill in "$raiz"/skills/*/; do
  [ -e "$skill" ] || continue
  nome="$(basename "$skill")"
  # A skill setup nunca foi copiada para a pasta pessoal.
  [ "$nome" = "setup" ] && continue
  [ -e "$destino/skills/$nome" ] || continue
  echo "skill copia-antiga $(estado "${skill%/}" "$destino/skills/$nome") $nome"
done

# Skills que já estiveram neste repositório e saíram. O plugin não as entrega,
# mas a cópia antiga continua na pasta pessoal de quem instalou antes.
for nome in tlc-spec-driven; do
  if [ -e "$destino/skills/$nome" ]; then
    echo "skill aposentada $nome"
  fi
done

if ! command -v claude >/dev/null 2>&1; then
  echo "mcp sem-cli"
  exit 0
fi

# Se a listagem falhar, não dá para afirmar que o MCP está faltando.
if ! lista="$(claude mcp list 2>&1)" || [ -z "$lista" ]; then
  echo "mcp erro $(echo "$lista" | tail -1)"
  exit 0
fi

oficial="$(echo "$lista" | grep -i 'mcp\.atlassian\.com' | head -1)"
outro="$(echo "$lista" | grep -i -E 'atlassian|jira' | head -1)"

if [ -n "$oficial" ]; then
  echo "mcp oficial $oficial"
elif [ -n "$outro" ]; then
  echo "mcp outro $outro"
else
  echo "mcp faltando"
fi
