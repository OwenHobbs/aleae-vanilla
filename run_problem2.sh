#!/bin/bash

DIR="problem2"
SUMMARY="summary.txt"

# Abort if directory exists
if [ -d "$DIR" ]; then
    echo "Error: directory '$DIR' already exists."
    echo "Aborting to prevent overwriting results."
    exit 1
fi

mkdir "$DIR"

# Create summary file with header
echo "MOI,Stealth_pct,Hijack_pct" > "$DIR/$SUMMARY"

for i in {1..10}
do
    echo "Running simulation for MOI = $i"

    # Create temp input file
    sed "s/^MOI [0-9]\+ N/MOI $i N/" lambda.in > "$DIR/lambda_temp.in"

    # Run simulation
    ./aleae "$DIR/lambda_temp.in" lambda.r 1000 -1 0 > "$DIR/moi${i}.txt"

    # Extract percentages
    stealth=$(grep "cI2 >= 145" "$DIR/moi${i}.txt" | awk -F'[()%]' '{print $2}')
    hijack=$(grep "Cro2 >= 55" "$DIR/moi${i}.txt" | awk -F'[()%]' '{print $2}')

    # Append to summary
    echo "$i,$stealth,$hijack" >> "$DIR/$SUMMARY"

done

echo "All simulations complete."
echo "Summary written to $DIR/$SUMMARY"
