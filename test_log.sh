#!/bin/bash

ALEAE="./aleae"
RFILE="log.r"
TRIALS=10000
TIME=-1
VERBOSITY=0
TOL=0.4   # tighten/loosen as needed

run_test() {
    local YVAL=$1

    echo "----------------------------------------"
    echo "Testing Y = $YVAL"

    # Modify Y initial value in log.in
    awk -v yval="$YVAL" '
    $1=="Y" {$2=yval}
    {print}
    ' log.in > tmp.in

    # Run simulation
    OUTPUT=$($ALEAE tmp.in $RFILE $TRIALS $TIME $VERBOSITY)

    # Extract average vector
    AVG_LINE=$(echo "$OUTPUT" | grep "avg \[")

    # Molecule order in log.in:
    # b, a, Y, c, Yp, W, m
    # So c is the 4th entry

    SIM_C=$(echo "$AVG_LINE" | sed 's/.*\[//' | sed 's/\]//' | awk -F',' '{print $4}')

    # Expected log2(Y)
    EXPECTED=$(echo "scale=6; l($YVAL)/l(2)" | bc -l)

    # Absolute error
    DIFF=$(echo "scale=6; $SIM_C - $EXPECTED" | bc -l)
    ABS_DIFF=$(echo "$DIFF" | awk '{print ($1<0)? -$1 : $1}')

    echo "Simulated c = $SIM_C"
    echo "Expected log2(Y) = $EXPECTED"
    echo "Absolute error = $ABS_DIFF"

    # Check tolerance
    COMP=$(echo "$ABS_DIFF < $TOL" | bc -l)

    if [ "$COMP" -eq 1 ]; then
        echo "PASS"
    else
        echo "FAIL"
    fi
}

# ===============================
# Run tests on powers of 2
# ===============================

run_test 1
run_test 2
run_test 4
run_test 8
run_test 16
run_test 32
run_test 64

rm -f tmp.in