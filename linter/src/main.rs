//! A rustc driver for TokTok's lints, built like clippy-driver.
#![feature(rustc_private)]

extern crate rustc_driver;
extern crate rustc_errors;
extern crate rustc_hir;
extern crate rustc_interface;
extern crate rustc_lint;
extern crate rustc_middle;
extern crate rustc_session;
extern crate rustc_span;

mod callgraph;
mod decode;
mod eval;
mod flow;
mod growth;
mod ids;
mod panics;
mod pure;
mod secrets;
mod summary;

use rustc_driver::Compilation;
use rustc_middle::ty::TyCtxt;

/// Registered with rustc so `expect` and `allow` work on them.
const LINTS: [&rustc_lint::Lint; 5] = [
    growth::UNBOUNDED_GROWTH,
    ids::RAW_ID,
    panics::PEER_PANIC,
    pure::IMPURE,
    secrets::SHOWN_SECRET,
];

struct Check;

impl rustc_driver::Callbacks for Check {
    fn config(&mut self, config: &mut rustc_interface::interface::Config) {
        config.register_lints = Some(Box::new(|_, store| {
            store.register_lints(&LINTS);
            store.register_late_lint_pass(Box::new(|_| Box::new(decode::Decode)));
            store.register_late_lint_pass(Box::new(|_| Box::new(growth::Growth)));
            store.register_late_lint_pass(Box::new(|_| Box::new(ids::Ids)));
            store.register_late_lint_pass(Box::new(|_| Box::new(panics::Panics)));
            store.register_late_lint_pass(Box::new(|_| Box::new(pure::Pure)));
            store.register_late_lint_pass(Box::new(|_| Box::new(secrets::Secrets)));
        }));
    }
}

struct Summarize;

impl rustc_driver::Callbacks for Summarize {
    // Register the lints here too so `peer_panic` respects `expect` when
    // building summaries.
    fn config(&mut self, config: &mut rustc_interface::interface::Config) {
        config.register_lints = Some(Box::new(|_, store| store.register_lints(&LINTS)));
    }

    fn after_analysis<'tcx>(
        &mut self,
        _compiler: &rustc_interface::interface::Compiler,
        tcx: TyCtxt<'tcx>,
    ) -> Compilation {
        let graph = callgraph::Graph::build(tcx);
        let prefix = summary::PREFIX;
        let effects = pure::effects(&graph);
        for f in &graph.bodies {
            let key = summary::key(tcx, f.to_def_id());
            for (kind, via) in &effects[f] {
                eprintln!("{prefix}\teffect\t{key}\t{kind}\t{via}");
            }
        }
        for (f, params) in growth::summaries(tcx, &graph) {
            let key = summary::key(tcx, f);
            for param in params {
                eprintln!("{prefix}\tgrows\t{key}\t{param}");
            }
        }
        for (f, param, what, place) in panics::summaries(tcx) {
            let key = summary::key(tcx, f);
            eprintln!("{prefix}\tpanics\t{key}\t{param}\t{what}\t{place}");
        }
        for def in ids::summaries(tcx) {
            let key = summary::key(tcx, def);
            eprintln!("{prefix}\tid\t{key}");
        }
        let (secrets, shows) = secrets::summaries(tcx, &graph);
        for def in secrets {
            let key = summary::key(tcx, def);
            eprintln!("{prefix}\tsecret\t{key}");
        }
        for (f, params) in shows {
            let key = summary::key(tcx, f);
            for param in params {
                eprintln!("{prefix}\tshows\t{key}\t{param}");
            }
        }
        Compilation::Stop
    }
}

fn main() {
    // The `-Z` flags and `register_tool` below are unstable.
    // SAFETY: no other threads are running yet.
    unsafe { std::env::set_var("RUSTC_BOOTSTRAP", "1") };
    let mut args: Vec<String> = std::env::args().collect();
    // Enable the `tokstyle` cfg and tool namespace; standard rustc builds
    // ignore `#[cfg_attr(tokstyle, tokstyle::...)]`.
    args.extend(
        [
            "--cfg=tokstyle",
            "-Zcrate-attr=feature(register_tool)",
            "-Zcrate-attr=register_tool(tokstyle)",
            // Check the MIR of a debug build in every build mode. An optimised
            // build has no overflow checks in its MIR and inlines calls. These
            // flags come last, so they override the flags of the build.
            "-Copt-level=0",
            "-Cdebug-assertions=on",
            "-Coverflow-checks=on",
        ]
        .map(str::to_owned),
    );
    // Run in summary-only mode when Bazel passes this cfg flag.
    if args.iter().any(|a| a == "--cfg=tokstyle_summary") {
        args.push("--cap-lints=allow".to_owned());
        rustc_driver::run_compiler(&args, &mut Summarize);
    } else {
        rustc_driver::run_compiler(&args, &mut Check);
    }
}
