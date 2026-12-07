#!/bin/bash

if [ -z "$1" ]; then
    echo "usage: build.sh <preset>"
    echo "presets:"
    grep -o -E '^    [a-z0-9-]+\)' variant.sh | tr -d ' )'
    exit 1
fi

# load variant settings
source ./variant.sh $1
if [ $? -ne 0 ]; then
    exit 1
fi

# build image
singularity build --fakeroot --build-arg "ARCH_FLAGS=$ARCH_FLAGS" $IMAGE $DEF
if [ $? -ne 0 ]; then
    echo "build.sh: build of $IMAGE failed"
    exit 1
fi
