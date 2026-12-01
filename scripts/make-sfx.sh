#!/usr/bin/env bash
# Membuat efek suara jurus dan irama ronde (AR2/Assets/Sounds/fx_*.wav) dari sintesis ffmpeg.
# Tanpa unduhan dan tanpa lisensi pihak ketiga. File dapat diganti paket Kenney (CC0) dengan
# nama yang sama tanpa mengubah kode.
#
# Pemakaian: scripts/make-sfx.sh   (butuh ffmpeg)
set -euo pipefail

OUT="$(cd "$(dirname "$0")/.." && pwd)/AR2/Assets/Sounds"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# synth <nama> <durasi> <ekspresi aevalsrc> [filter tambahan]
synth() {
  local name="$1" dur="$2" expr="$3" filters="${4:-anull}"
  local raw="$TMP/$name.wav"
  ffmpeg -hide_banner -loglevel error -y \
    -f lavfi -i "aevalsrc='$expr':s=44100:d=$dur" \
    -af "$filters" -ac 1 -ar 44100 -c:a pcm_s16le "$raw"
  # Normalisasi puncak ke -1 dBFS seperti suara lain di AR2/Assets/Sounds
  local peak
  peak=$(ffmpeg -hide_banner -i "$raw" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \(-*[0-9.]*\) dB.*/\1/p')
  local gain
  gain=$(awk -v p="$peak" 'BEGIN { printf "%.2f", -1 - p }')
  ffmpeg -hide_banner -loglevel error -y -i "$raw" -af "volume=${gain}dB" -c:a pcm_s16le "$OUT/$name.wav"
  echo "$name.wav  ${dur}s  (+${gain} dB)"
}

NOISE='(random(0)*2-1)'

# Tiup: desis angin yang membesar lalu mereda
synth fx_blow 0.45 "$NOISE*sin(PI*t/0.45)" "highpass=f=500,lowpass=f=2800,bandpass=f=1200:w=1.5"

# Sayang: dua nada naik yang lembut
synth fx_love 0.35 "if(lt(t,0.15), sin(2*PI*660*t)*exp(-t*10), sin(2*PI*880*t)*exp(-(t-0.15)*8))*min(1,mod(t,0.15)*300)*(1+0.3*sin(2*PI*5*t))"

# Kaget: sapuan naik cepat
synth fx_scare 0.3 "(sin(2*PI*(400*t+2000*t*t))+0.3*sin(6*PI*(400*t+2000*t*t)))*(1-t/0.3)*min(1,t*300)"

# Pusing: nada bergoyang yang turun
synth fx_dizzy 0.45 "sin(2*PI*(900*t-555*t*t)+3*sin(2*PI*12*t))*(1-t/0.45)*min(1,t*300)"

# Bonk: dentum jatuh lalu "boing"
synth fx_bonk 0.4 "sin(2*PI*(80*t+8.8*(1-exp(-25*t))))*exp(-t*18)+0.5*gt(t,0.05)*sin(2*PI*180*t+6*sin(2*PI*9*t))*exp(-(t-0.05)*6)"

# Geli: tiga blip tinggi
synth fx_tickle 0.3 "sin(2*PI*1200*t)*between(t,0,0.07)*exp(-t*30)+sin(2*PI*1500*t)*between(t,0.09,0.16)*exp(-(t-0.09)*30)+sin(2*PI*1800*t)*between(t,0.18,0.25)*exp(-(t-0.18)*30)"

# Gaya: "ting" berkilau
synth fx_pose 0.45 "(sin(2*PI*1568*t)+0.6*sin(2*PI*2349*t)+0.4*sin(2*PI*3136*t))*exp(-t*7)*min(1,t*500)"

# Tos: tepukan pendek ganda
synth fx_highfive 0.25 "$NOISE*(exp(-t*35)+0.5*gt(t,0.025)*exp(-(t-0.025)*40))" "bandpass=f=1600:w=1.2"

# Beku: kerlip es yang tinggi
synth fx_freeze 0.45 "(sin(2*PI*2637*t)+sin(2*PI*3136*t)+sin(2*PI*3520*t))*(0.6+0.4*sin(2*PI*20*t))*sin(PI*t/0.45)"

# Hmph: dengus rendah
synth fx_hmph 0.3 "($NOISE*0.7+0.6*sin(2*PI*110*t))*sin(PI*t/0.3)" "lowpass=f=600"

# Kombo naik: arpeggio C-E-G-C
synth fx_combo 0.55 "(sin(2*PI*523*t)*between(t,0,0.12)+sin(2*PI*659*t)*between(t,0.12,0.24)+sin(2*PI*784*t)*between(t,0.24,0.36)+sin(2*PI*1047*t)*gt(t,0.36)*exp(-(t-0.36)*6))*min(1,mod(t,0.12)*400)"

# Irama: dentum rendah, ketukan tinggi, dan detak jantung
synth fx_beat 0.14 "sin(2*PI*(55*t+2.17*(1-exp(-30*t))))*exp(-t*22)"
synth fx_beat_hi 0.06 "$NOISE*exp(-t*90)" "highpass=f=6000"
# Detak jantung ≤ 0,11 dtk: dua detak berjarak 0,12 dtk memakai pemutar yang sama
synth fx_heart 0.11 "sin(2*PI*(45*t+1.8*(1-exp(-25*t))))*exp(-t*30)" "lowpass=f=300"
