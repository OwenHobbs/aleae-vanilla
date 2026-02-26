#!/bin/bash
set -u

ALEAE="./aleae"
INFILE="log_mult.in"
RFILE="log_mult.r"

TRIALS=1000
TIME=-1
VERBOSITY=0
TOL=1.6   # acceptable stochastic error in Z

TMP_IN="tmp_log_mult.in"

die() { echo "ERROR: $*" >&2; exit 1; }

is_power_of_two() {
  local n=$1
  (( n > 0 )) || return 1
  (( (n & (n-1)) == 0 ))
}

get_species_index_from_infile() {
  local species=$1
  local file=$2
  local idx=0
  local zidx=0

  while read -r name rest; do
    [[ -z "${name:-}" ]] && continue
    [[ "$name" == \#* ]] && continue
    ((idx++))
    if [[ "$name" == "$species" ]]; then
      zidx=$idx
      break
    fi
  done < "$file"

  echo "$zidx"
}

run_test() {
  local XVAL=$1
  local YVAL=$2

  echo "----------------------------------------"
  echo "Testing X = $XVAL, Y = $YVAL"

  if ! is_power_of_two "$YVAL"; then
    echo "WARNING: Y=$YVAL is not a power of 2; log2(Y) may not be an integer."
  fi

  # Build tmp .in with updated X, Y, and Wmul GE threshold = X
  awk -v xval="$XVAL" -v yval="$YVAL" '
    $1=="X" { $2=xval }
    $1=="Y" { $2=yval }
    $1=="Wmul" && $3=="GE" { $4=xval }
    { print }
  ' "$INFILE" > "$TMP_IN" || die "Failed to write $TMP_IN"

  # Find the index of Z in the avg vector (based on line order in tmp.in)
  local Z_IDX
  Z_IDX=$(get_species_index_from_infile "Z" "$TMP_IN")
  [[ "$Z_IDX" != "0" ]] || die "Could not find species Z in $TMP_IN"

  # Run simulation
  local OUTPUT
  OUTPUT=$("$ALEAE" "$TMP_IN" "$RFILE" "$TRIALS" "$TIME" "$VERBOSITY") || die "aleae failed"

  # Extract avg line
  local AVG_LINE
  AVG_LINE=$(printf "%s\n" "$OUTPUT" | grep -m1 '^avg \[') || die "Could not find avg [ ... ] line"

  # Turn "avg [a, b, c]" into "a, b, c"
  local AVG_CSV
  AVG_CSV=$(printf "%s\n" "$AVG_LINE" | sed -E 's/^avg \[//; s/\]$//')

  # Extract Z using the detected index
  local SIM_Z
  SIM_Z=$(printf "%s\n" "$AVG_CSV" | awk -v idx="$Z_IDX" -F',' '{
    gsub(/^[ \t]+|[ \t]+$/, "", $idx);
    print $idx
  }')

  # Expected: X * log2(Y)  (using natural logs in bc)
  local EXPECTED
  EXPECTED=$(echo "scale=10; ($XVAL) * (l($YVAL)/l(2))" | bc -l)

  # Absolute error
  local ABS_DIFF
  ABS_DIFF=$(echo "scale=10; z=$SIM_Z-$EXPECTED; if (z<0) -z else z" | bc -l)

  # echo "Z index in avg vector = $Z_IDX"
  echo "Simulated Z  = $SIM_Z"
  echo "Expected Z   = $EXPECTED"
  echo "Abs error    = $ABS_DIFF"

  # Pass/fail
  local COMP
  COMP=$(echo "$ABS_DIFF <= $TOL" | bc -l)
  if [[ "$COMP" -eq 1 ]]; then
    echo "PASS"
  else
    echo "FAIL"
  fi
}

# ===============================
# Test cases (powers of 2 are best)
# ===============================
run_test 4 32   # expect 20
run_test 2 8    # expect 6
run_test 5 16   # expect 20
run_test 3 4    # expect 6
run_test 10 64  # expect 60
run_test 10 4

rm -f "$TMP_IN"