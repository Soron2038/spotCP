#!/bin/bash
set -e

# Build Rust library in release mode
cd spotcp-core
cargo build --release

# Generate Swift bindings using UniFFI
cargo run --bin uniffi-bindgen generate \
    --library target/release/libspotcp_core.dylib \
    --language swift \
    --out-dir ../spotCP-app/Sources/Generated

echo "✅ Swift bindings generated successfully"
