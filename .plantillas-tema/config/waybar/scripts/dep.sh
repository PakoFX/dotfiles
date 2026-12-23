#!/usr/bin/env bash
# Centro de la barra: SÁB 15 NOV · punto de color (bandera de la pista). La hora es reloj barra.
# La bandera depende de la batería: verde = pista libre, amarilla = batería baja,
# roja = batería crítica, a cuadros = conectado y al 100 %.
d=$(LC_TIME=es_MX.UTF-8 date +"%a %-d %b" | tr -d '.' | tr '[:lower:]' '[:upper:]')
full=$(LC_TIME=es_MX.UTF-8 date +"%A %-d de %B %Y")
cap=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1)
st=$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -1)
flag="PISTA LIBRE"; col="#7fd6a8"; cls="verde"
if [ -n "$cap" ]; then
  if [ "$st" = Discharging ] && [ "$cap" -le 10 ]; then flag="BANDERA ROJA"; col="#d8323c"; cls="roja"
  elif [ "$st" = Discharging ] && [ "$cap" -le 25 ]; then flag="BANDERA AMARILLA"; col="#f2c76b"; cls="amarilla"
  elif [ "$st" = Full ] || { [ "$st" != Discharging ] && [ "$cap" -ge 100 ]; }; then flag="BANDERA A CUADROS"; col="#f2ead8"; cls="cuadros"
  fi
fi
printf '{"text":"<span weight=\\"700\\" letter_spacing=\\"800\\">%s</span>  <span size=\\"8pt\\" foreground=\\"%s\\">●</span>","class":"%s","tooltip":"%s\\n%s · batería %s%%\\nClic: calendario"}\n' "$d" "$col" "$cls" "$full" "$flag" "${cap:-?}"
