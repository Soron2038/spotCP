#!/bin/bash
set -e

# Create test directory structure
mkdir -p test-data/{documents,images,code}

# Create test files
echo "Test document 1" > test-data/documents/readme.txt
echo "Test document 2" > test-data/documents/notes.md
echo "Sample code" > test-data/code/main.swift
echo "More code" > test-data/code/utils.rs
echo "Configuration" > test-data/config.json

# Create subdirectories
mkdir -p test-data/documents/archive
echo "Old document" > test-data/documents/archive/old.txt

echo "✅ Test data created successfully"
ls -la test-data/
