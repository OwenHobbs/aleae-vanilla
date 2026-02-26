#!/bin/bash
set -euo pipefail

ALEAE="./aleae"
INFILE="log_exp.in"
RFILE="log_exp.r"

TRIALS=1000
TIME=-1
VERBOSITY=0

TOL_ABS=1.0      # absolute tolerance on Y
TOL_REL=0.05     # relative tolerance on Y (5%)

TMP_IN="tmp_log_exp.in"

die() { echo "ERROR: $*" >&2; exit 1; }

is_power_of_two() {
  local n=$1
  (( n > 0 )) || return 1
  (( (n & (n-1)) == 0 ))
}

ilog2_pow2() {
  local n=$1
  local k=0
  while (( n > 1 )); do
    n=$((n >> 1))
    k=$((k + 1))
  done
  echo "$k"
}

get_species_index_from_infile() {
  local species=$1
  local file=$2
  local idx=0

  while read -r name rest; do
    [[ -z "${name:-}" ]] && continue
    [[ "$name" == \#* ]] && continue
    ((idx++))
    if [[ "$name" == "$species" ]]; then
      echo "$idx"
      return
    fi
  done < "$file"

  echo "0"
}

extract_avg_value_by_index() {
  local avg_line=$1
  local idx=$2
  local csv
  csv=$(printf "%s\n" "$avg_line" | sed -E 's/^avg \[//; s/\]$//')
  printf "%s\n" "$csv" | awk -v i="$idx" -F',' '{
    gsub(/^[ \t]+|[ \t]+$/, "", $i);
    print $i
  }'
}

run_test() {
  local XVAL=$1

  echo "----------------------------------------"
  echo "Testing X = $XVAL"

  if ! is_power_of_two "$XVAL"; then
    echo "WARNING: X=$XVAL is not a power of 2; expected behavior may not be integer-accurate."
  fi

  awk -v xval="$XVAL" '
    $1=="X" { $2=xval }
    { print }
  ' "$INFILE" > "$TMP_IN"

  local Y_IDX WEXP_IDX
  Y_IDX=$(get_species_index_from_infile "Y" "$TMP_IN")
  WEXP_IDX=$(get_species_index_from_infile "Wexp" "$TMP_IN")
  [[ "$Y_IDX" != "0" ]] || die "Could not find species Y in $TMP_IN"
  [[ "$WEXP_IDX" != "0" ]] || die "Could not find species Wexp in $TMP_IN"

  local OUTPUT AVG_LINE
  OUTPUT=$("$ALEAE" "$TMP_IN" "$RFILE" "$TRIALS" "$TIME" "$VERBOSITY") || die "aleae failed"
  AVG_LINE=$(printf "%s\n" "$OUTPUT" | grep -m1 '^avg \[') || die "Could not find avg [ ... ] line"

  local SIM_Y SIM_WEXP
  SIM_Y=$(extract_avg_value_by_index "$AVG_LINE" "$Y_IDX")
  SIM_WEXP=$(extract_avg_value_by_index "$AVG_LINE" "$WEXP_IDX")

  local EXPECTED_Y EXPECTED_WEXP
  EXPECTED_Y="$XVAL"
  EXPECTED_WEXP="$(ilog2_pow2 "$XVAL")"

  local ABS_DIFF REL_DIFF ALLOW
  ABS_DIFF=$(echo "scale=10; d=$SIM_Y-$EXPECTED_Y; if (d<0) -d else d" | bc -l)
  REL_DIFF=$(echo "scale=10; if ($EXPECTED_Y==0) 0 else $ABS_DIFF/$EXPECTED_Y" | bc -l)
  ALLOW=$(echo "scale=10; a=$TOL_ABS; b=$TOL_REL*$EXPECTED_Y; if (a>b) a else b" | bc -l)

  echo "Y index   = $Y_IDX"
  echo "Wexp index= $WEXP_IDX"
  echo "Sim Y     = $SIM_Y"
  echo "Exp Y     = $EXPECTED_Y"
  echo "Abs err   = $ABS_DIFF   (allow <= $ALLOW)"
  echo "Rel err   = $REL_DIFF"
  echo "Sim Wexp  = $SIM_WEXP"
  echo "Exp Wexp  = $EXPECTED_WEXP"

  local PASS
  PASS=$(echo "$ABS_DIFF <= $ALLOW" | bc -l)
  if [[ "$PASS" -eq 1 ]]; then
    echo "PASS"
  else
    echo "FAIL"
  fi
}

# --------------------------
# Test cases (powers of 2)
# --------------------------
run_test 2
run_test 4
run_test 8
run_test 16
run_test 32
run_test 64

rm -f "$TMP_IN"