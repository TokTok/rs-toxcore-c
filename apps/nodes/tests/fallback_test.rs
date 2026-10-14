/// Verify that all built-in fallback bootstrap node entries parse without error.
#[test]
fn all_built_in_nodes_parse() {
    assert!(!nodes::fallback_nodes().is_empty());
}
