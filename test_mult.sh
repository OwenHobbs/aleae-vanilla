#!/bin/bash

ALEAE="./aleae"
INFILE="mult.in"
RFILE="mult.r"
TRIALS=10000
TIME=-1
VERBOSITY=0
TOL=0.5   # allow small stochastic error

run_test() {
    local XVAL=$1
    local YVAL=$2

    echo "----------------------------------------"
    echo "Testing X = $XVAL, Y = $YVAL"

    # Modify mult.in with new X and Y
    awk -v xval="$XVAL" -v yval="$YVAL" '
    $1=="X" {$2=xval}
    $1=="Y" {$2=yval}
    {print}
    ' mult.in > tmp.in

    # Run simulation
    OUTPUT=$($ALEAE tmp.in $RFILE $TRIALS $TIME $VERBOSITY)

    # Extract avg line
    AVG_LINE=$(echo "$OUTPUT" | grep "avg \[")

    # Extract Z (5th entry)
    SIM_Z=$(echo "$AVG_LINE" | tr -d 'avg []' | awk -F',' '{print $5}')

    # Expected multiplication
    EXPECTED=$(echo "scale=4; $XVAL * $YVAL" | bc -l)

    # Absolute error
    DIFF=$(echo "scale=4; $SIM_Z - $EXPECTED" | bc -l)
    ABS_DIFF=$(echo "$DIFF" | awk '{print ($1<0)? -$1 : $1}')

    echo "Simulated Z = $SIM_Z"
    echo "Expected Z = $EXPECTED"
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
# Run test cases
# ===============================

run_test 4 5
run_test 2 3
run_test 6 7
run_test 1 8
run_test 10 10

rm -f tmp.in