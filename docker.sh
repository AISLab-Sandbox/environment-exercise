#!/bin/bash

docker build -t base . # build the base image
docker run -it --rm base # run the base image interactively