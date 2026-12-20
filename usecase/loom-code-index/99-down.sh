#!/bin/sh
# Stop the stack and delete its volumes (index, memories, mirrors). The images stay.
set -eu
. "$(dirname "$0")/_env.sh"
compose down -v
