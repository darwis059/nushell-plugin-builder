#!/usr/bin/env nu

print ($env | get -o REPOSITORY)
def main [repository: string plugin_ver: string do_patch: bool] {
    # let plugin_ver = $env.PLUGIN_VER
    let src = $env.GITHUB_WORKSPACE

    print 'do file patch'

    cd $src

    ls

    # if ($repository == 'averyfreeman/nu_plugin_ipscan') {
    #     cd 'nu-plugin-ipscan'
    # }
    # Check workspace status and determine the prefix path
    let cargo = open Cargo.toml

    # Detect workspace dependencies structure
    let has_workspace_deps = not ($cargo | get -o workspace.dependencies | is-empty)
    let dep_prefix = if $has_workspace_deps { "workspace.dependencies" } else { "dependencies" }
    let dev_prefix = if $has_workspace_deps { "workspace.dev-dependencies" } else { "dev-dependencies" }

    mut patched = $cargo
    for dep in [nu-plugin nu-protocol nuon nu-path nu-plugin-test-support nu-cmd-lang nu-cmd-base nu-utils nu_plugin_polars nu-color-config nu-engine] {
        let prefix = if $dep in [nu-plugin-test-support nu-cmd-lang] { $dev_prefix } else { $dep_prefix }
        let dep_path = ($prefix | split row '.' | append $dep | into cell-path)
        let current = ($patched | get -o $dep_path)
        if ($current | is-empty) { continue }

        # Replace local path dependencies with registry versions.
        let replacement = if $dep == 'nu-protocol' {
            {version: $plugin_ver, features: ['plugin']}
        } else {
            $plugin_ver
        }
        $patched = ($patched | update $dep_path $replacement)
    }
    $patched | save -f Cargo.toml

    print (open Cargo.toml | table -e)

    # let is_not_workspaces = open Cargo.toml | get -o workspace | is-empty 

    # if ($do_patch == true and $is_not_workspaces) {
    #     open Cargo.toml | 
    #         update dependencies.nu-plugin $plugin_ver | 
    #         update dependencies.nu-protocol { version: $plugin_ver features: ['plugin'] } | 
    #         if 'nuon' in ($in | get dependencies) { $in | update dependencies.nuon $plugin_ver } else { $in } | 
    #         if 'nu-path' in ($in | get dependencies) { $in | update dependencies.nu-path $plugin_ver } else { $in } | 
    #         if 'nu-plugin-test-support' in ($in | get -o dev-dependencies | default {}) { $in | update dev-dependencies.nu-plugin-test-support $plugin_ver } else { $in } | 
    #         if 'nu-cmd-lang' in ($in | get -o dev-dependencies | default {}) { $in | update dev-dependencies.nu-cmd-lang $plugin_ver } else { $in } | 
    #         if 'nu-cmd-base' in ($in | get dependencies) { $in | update dependencies.nu-cmd-base $plugin_ver } else { $in } | 
    #         save -f Cargo.toml
    # } else {
    #     open Cargo.toml | 
    #         update workspace.dependencies.nu-plugin $plugin_ver | 
    #         update workspace.dependencies.nu-protocol { version: $plugin_ver features: ['plugin'] } | 
    #         if 'nuon' in ($in | get workspace.dependencies) { $in | update workspace.dependencies.nuon $plugin_ver } else { $in } | 
    #         if 'nu-path' in ($in | get workspace.dependencies) { $in | update workspace.dependencies.nu-path $plugin_ver } else { $in } | 
    #         if 'nu-plugin-test-support' in ($in | get -o workspace.dev-dependencies | default {}) { $in | update workspace.dev-dependencies.nu-plugin-test-support $plugin_ver } else { $in } | 
    #         if 'nu-cmd-lang' in ($in | get -o workspace.dev-dependencies | default {}) { $in | update workspace.dev-dependencies.nu-cmd-lang $plugin_ver } else { $in } | 
    #         if 'nu-cmd-base' in ($in | get workspace.dependencies) { $in | update workspace.dependencies.nu-cmd-base $plugin_ver } else { $in } | 
    #         save -f Cargo.toml
    # }

    # if $repository == 'FMotalleb/nu_plugin_qr_maker' {
    #     # patch version
    #     let insert = [
    #         'fn version(&self) -> String {'
    #         '    env!("CARGO_PKG_VERSION").into()'
    #         '}'
    #         'fn commands(&self)'
    #     ]
    #     let src = open src/main.rs
    #     if ($src | find CARGO_PKG_VERSION | is-empty) {
    #         $src | str replace 'fn commands(&self)' ($insert | str join (char nl)) | save -f src/main.rs
    #     }
    # }

    if $repository in ['devyn/nu_plugin_explore_ir' 'amtoine/nu_plugin_explore'] {
        open src/main.rs | str replace --all 'usage(&self)' 'description(&self)' | save -f src/main.rs
    }

    # if $repository == 'FMotalleb/nu_plugin_qr_maker' {
    #     let src = open --raw src/main.rs
    #     let impl_header = 'impl nu_plugin::Plugin for QrPlugin {'
    #     let version_impl = [
    #         $impl_header
    #         '    fn version(&self) -> String {'
    #         '        env!("CARGO_PKG_VERSION").into()'
    #         '    }'
    #     ] | str join (char nl)
    #     if not ($src | str contains 'fn version(&self)') {
    #         if not ($src | str contains $impl_header) {
    #             error make {msg: 'Cannot find the QrPlugin implementation to add version()'}
    #         }
    #         $src | str replace $impl_header $version_impl | save -f src/main.rs
    #     }
    #     open src/to_qr.rs | str replace --all 'usage(&self)' 'description(&self)' | save -f src/to_qr.rs
    # }

    if $repository == 'JosephTLyons/nu_plugin_units' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        cargo update
    }

    if $repository == 'averyfreeman/nu_plugin_ipscan' {
        let sdk_dir = ($env.RUNNER_TEMP | path join 'npcap-sdk-1.17')
        let sdk_zip = ($env.RUNNER_TEMP | path join 'npcap-sdk-1.17.zip')
        http get --raw https://npcap.com/dist/npcap-sdk-1.17.zip | save -f $sdk_zip
        mkdir $sdk_dir
        tar -xf $sdk_zip -C $sdk_dir
        let sdk_lib = ($sdk_dir | path join 'Lib' 'x64')
        if not ($sdk_lib | path join 'Packet.lib' | path exists) {
            error make {msg: 'Npcap SDK is missing the x64 Packet.lib import library'}
        }
        $env.LIB = ([$sdk_lib ($env.LIB? | default '')] | str join ';')
        # Export the library path to subsequent GitHub Actions steps.
        $"LIB=($env.LIB)\n" | save --append $env.GITHUB_ENV
    }

    if $repository == 'Com6235/nu-plugin-http-server' {
        patch-file-line --file_path 'src/commands/mod.rs' [
            { line: 27, text: '        Value::String { val, internal_span: _, .. } => (val.as_bytes().to_vec(), parse_pipeline_mime(meta, "text/plain")),' },
            { line: 28, text: '        Value::Nothing { internal_span: _, .. } => (vec![], String::from("text/plain")),' },
            { line: 29, text: '        Value::Bool { val, internal_span: _, .. } => ((if val { "true" } else { "false" }).as_bytes().to_vec(), parse_pipeline_mime(meta, "text/plain")),' },
            { line: 30, text: '        Value::Binary { val, internal_span: _, .. } => (val.into_owned(), parse_pipeline_mime(meta, "application/octet-stream")),' },
            { line: 41, text: '        Value::Binary { val, internal_span: _, .. } => Ok((val.into_owned(), parse_pipeline_mime(meta, "application/octet-stream"))),' },
            { line: 42, text: '        Value::String { val, internal_span: _, .. } => Ok((val.as_bytes().to_vec(), parse_pipeline_mime(meta, "text/plain"))),' }
        ]

        patch-file-line --file_path 'src/commands/serve.rs' [
            { line: 22, text: `    fn examples(&self) -> Vec<Example<'_>> {` }
        ]

        patch-file-line --file_path 'src/router/server.rs' [
            { line: 36, text: '' },
            { line: 37, text: '' },
            { line: 38, text: '' }
        ]

        if $plugin_ver != '0.118.0' { nu toolbox.nu }
    }

    # last update 2 years ago
    if $repository == 'fdncred/nu_plugin_bg' {
        let codes = open src/main.rs | lines
        if (($codes | slice 109..112 | str join '' | str replace --regex --all '\s*' '') == 'Ok(Value::Int{val:process.id()asi64,internal_span:value_span,})') {
            $codes | update 110 '' | update 111 '' | update 112 '' | update 109 '        Ok(Value::int(process.id() as i64, value_span))' | str join (char nl) | save -f src/main.rs
        }
    }

    if $repository == 'mrxiaozhuox/nu_plugin_sled' {
        patch-file-line --file_path 'src/commands/open.rs' [
            { line: 56, text: '            .input_output_type(Type::Nothing, Type::record())' },
        ]

        patch-file-line --file_path 'src/commands/save.rs' [
            { line: 41, text: '            .input_output_type(Type::record(), Type::Nothing)' },
        ]
    #    open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
    #    rm Cargo.lock
    #    cargo update
    #    cargo update -p libc
        # open src\commands\open.rs | lines | 
        #     update 55 ".input_output_type(Type::Nothing, Type::record())" | str join (char nl) | save -f src/commands/open.rs
        # open src/commands/save.rs | lines | 
        #     update 40 ".input_output_type(Type::record(), Type::Nothing)" | str join (char nl) | save -f src/commands/save.rs
    }

    if $repository == 'x_nushell-works/nu_plugin_secret' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        cargo update
    }

    if $repository == 'ArmoredPony/nu_plugin_hashes' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | upsert dependencies.blake3 { version: "=1.8.3", optional: true, default-features: false, features: ["std", "traits-preview"] } | save -f Cargo.toml
        cargo update -p blake3
        cargo update
    }
    if $repository == 'windtail/nu_plugin_unzip' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        cargo update
        patch-file-line --file_path 'src/lib.rs' [
            { line: 158, text: '                    Type::Table(vec![' },
            { line: 162, text: '                    ].into()),' }
        ]
    }

    if $repository == 'alex-kattathra-johnson/nu_plugin_ws' {
        patch-file-line --file_path 'src/lib.rs' [
            { line: 141, text: '                                val.into_owned()' }
        ]

    }
    if $repository == 'punund/nu_plugin_socket' {
        patch-file-line --file_path  'src\listen.rs' [
            { line: 125, text: '        .map_err(|e| nu_protocol::LabeledError::new("Failed to set read timeout")' },
            { line: 126, text: '            .with_help(e.to_string())' },
            { line: 127, text: '            .with_label("here", head)' },
            { line: 128, text: '        )?;' },
            { line: 129, text: '' },
            { line: 130, text: '' },
            { line: 131, text: '' },
            { line: 133, text: '    let bytes_read = stream.read(&mut request_bytes).map_err(|e| nu_protocol::LabeledError::new("Failed to read from socket")' },
            { line: 134, text: '        .with_help(format!("This can happen if the client disconnects or the read times out. {}", e))' },
            { line: 135, text: '        .with_label("here", head)' },
            { line: 136, text: '    )?;' },
            { line: 154, text: '        Value::Binary { val, .. } => val.to_vec(),' },
            { line: 155, text: '        other => return Err(nu_protocol::LabeledError::new("Unsupported closure output")' },
            { line: 156, text: '            .with_help("The closure for `socket listen` must return a string or binary value.")' },
            { line: 157, text: '            .with_label(format!("Expected string or binary from closure, but got {}.", other.get_type()), head)' },
            { line: 158, text: '            .into())' },
            { line: 159, text: '' },
            { line: 160, text: '' },
            { line: 161, text: '' },
            { line: 165, text: '        nu_protocol::LabeledError::new("Failed to write to socket")' },
            { line: 166, text: '            .with_help(e.to_string())' },
            { line: 167, text: '            .with_label("here", head)' },
            { line: 168, text: '' },
            { line: 169, text: '' },
            { line: 170, text: '' },
            { line: 171, text: '' },
        ]
        patch-file-line --file_path  'src\connect.rs' [
            { line: 87, text: '            Value::Binary { val, .. } => val.to_vec(),' },
            { line: 190, text: '                path_columns: vec![],});' },
        ]
    }

    # if $repository == 'dead10ck/nu_plugin_dns' {
    #     patch-file-line --file_path  'src\dns\serde.rs' [
    #         { line: 332, text: '                            Value::Binary { val: bin_val, .. } => Ok(bin_val.to_vec()),' },
    #     ]
    # }
    
    if $repository == 'unthingable/nu_plugin_logic' {
        patch-file-line --file_path  'src\commands\solve.rs' [
            { line: 24, text: '            ShellError::from(' },
            { line: 25, text: '                LabeledError::new(msg)' },
            { line: 26, text: '                    .with_label("structural mismatch in pattern", span),' },
            { line: 27, text: '            ),' },
            { line: 28, text: '' },
            { line: 29, text: '' },
            { line: 30, text: '' },
        ]
    }

    if $repository == 'dam4rus/nu_plugin_nuts' {
        # open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | upsert dependencies.nu-utils '0.114.0' | save -f Cargo.toml
        # cargo update

        patch-file-line --file_path  'src\commands\publish.rs' [
            { line: 29, text: '                ("headers", Type::record()),' },
            { line: 30, text: '                ("payload", Type::String),' },
            { line: 36, text: '                ("headers", Type::record()),' },
            { line: 37, text: '                ("payload", Type::Binary),' }
        ]
    }

    if $repository == 'cablehead/nu_plugin_http_serve' {
        patch-file-line --file_path 'src/serve.rs' [
            { line: 35, text: '                SyntaxShape::Closure(Some(vec![SyntaxShape::Record(vec![].into())])),' },
            { line: 168, text: '    let result = engine.eval_closure_with_stream(' },
            { line: 334, text: '        Value::Binary { val, .. } => val.into_owned(),' }
        ]
    }

    if $repository == 'glcraft/nu_plugin_from_more' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        cargo update
    }
    if $repository == 'nushell-works/nu_plugin_nw_ulid' {
        # open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        # cargo update
        patch-file-line --file_path  'src\commands\encode.rs' [
            { line: 64, text: '                Value::Binary { val, .. } => val.into_owned(),' },
            { line: 74, text: '                PipelineData::Value(Value::Binary { val, .. }, _) => val.into_owned(),' },
            { line: 216, text: '                Value::Binary { val, .. } => val.into_owned(),' },
            { line: 226, text: '                PipelineData::Value(Value::Binary { val, .. }, _) => val.into_owned(),' },
        ]
        patch-file-line --file_path  'src\commands\sort.rs' [
            { line: 102, text: '                let mut sorted_vals = vals.into_owned();' },
        ]
    }    
    if $repository == 'eggcaker/nu_plugin_to_xlsx' {
        open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | save -f Cargo.toml
        cargo update
    }
    
    if $repository == 'cristianbdg/nu_plugin_cer' {
        replace-source 'src/command.rs' 'fn usage(&self)' 'fn description(&self)'
    }

    if $repository == 'nushell-works/nu_plugin_secret' {
        #patch-file-line --file_path 'src\secret_types\operations.rs' [
        #    { line: 50, text: '        _ => Err(ShellError::Generic {' },
        #    { line: 84, text: '             return Err(ShellError::Generic {' },
        #    { line: 101, text: '         return Err(ShellError::Generic {' },
        #    { line: 112, text: '         .ok_or_else(|| ShellError::Generic {' }
        #]
        # patch-file 'src\secret_types\operations.rs' 'ShellError::GenericError' 'ShellError::Generic '
        patch-file-line --file_path 'src/commands/config_export.rs' [
            { line: 67, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/config_import.rs' [
            { line: 98, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/config_reset.rs' [
            { line: 86, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/config_show.rs' [
            { line: 91, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/config_validate.rs' [
            { line: 181, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' },
            { line: 628, text: '            .contains(&(Type::Nothing, Type::record())));' }
        ]

        patch-file-line --file_path 'src/commands/configure.rs' [
            { line: 105, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/contains.rs' [
            { line: 87, text: '                let search_value_list = Value::list(search_list.to_vec(), span);' }
        ]

        patch-file-line --file_path 'src/commands/info.rs' [
            { line: 18, text: '            .input_output_types(vec![(Type::Nothing, Type::record())])' }
        ]

        patch-file-line --file_path 'src/commands/unwrap.rs' [
            { line: 29, text: '                    Type::record(),' }
        ]

        patch-file-line --file_path 'src/commands/wrap.rs' [
            { line: 123, text: '                        let secret = SecretBinary::new(val.to_vec());' },
            { line: 127, text: '                        let secret = SecretList::new(vals.to_vec());' }
        ]

        patch-file-line --file_path 'src/commands/wrap_with.rs' [
            { line: 112, text: '                        let secret = SecretBinary::new_with_template(val.to_vec(), template);' },
            { line: 116, text: '                        let secret = SecretList::new_with_template(vals.to_vec(), template);' }
        ]

        patch-file-line --file_path 'src/secret_types/operations.rs' [
            { line: 50, text: '        _ => Err(ShellError::Generic(' },
            { line: 51, text: '            nu_protocol::shell_error::generic::GenericError::new(' },
            { line: 52, text: '                format!("Operator {operator:?} is not supported for {type_name}"),' },
            { line: 53, text: '                "",' },
            { line: 54, text: '                op,' },
            { line: 55, text: '            )' },
            { line: 56, text: '        )),' },
            { line: 84, text: '            return Err(ShellError::Generic(' },
            { line: 85, text: '                nu_protocol::shell_error::generic::GenericError::new(' },
            { line: 86, text: '                    format!("Operator {operator:?} is not supported for {type_name}"),' },
            { line: 87, text: '                    "",' },
            { line: 88, text: '                    op,' },
            { line: 89, text: '                )' },
            { line: 90, text: '            ));' },
            { line: 101, text: '        return Err(ShellError::Generic(' },
            { line: 102, text: '            nu_protocol::shell_error::generic::GenericError::new(' },
            { line: 103, text: '                format!("Ordering comparison requires two {type_name} values"),' },
            { line: 104, text: '                "right-hand side is not the same secret type",' },
            { line: 105, text: '                op,' },
            { line: 106, text: '            )' },
            { line: 107, text: '        ));' },
            { line: 112, text: '        .ok_or_else(|| ShellError::Generic(' },
            { line: 113, text: '            nu_protocol::shell_error::generic::GenericError::new(' },
            { line: 114, text: '                format!("Values are not orderable for {type_name}"),' },
            { line: 115, text: '                "comparison is undefined (e.g., NaN)",' },
            { line: 116, text: '                op,' },
            { line: 117, text: '            )' },
            { line: 118, text: '        ))?;' }
        ]


    }
    
    if $repository == 'yybit/nu_plugin_x509' {
        patch-file-line --file_path  'src\gen.rs' [
            { line: 56, text: '                   Type::Record(vec![' },
            { line: 59, text: '                   ].into()),' }
        ]
        patch-file-line --file_path  'src\parse.rs' [
            { line: 90, text: '   .map(|serial| hex::encode(serial.as_ref() as &[u8]))' }
        ]
    }

    if $repository == 'kik4444/nu_plugin_mime' {
    #    open Cargo.toml | upsert dependencies.windows-sys '0.61.2' | upsert dependencies.nu-utils '0.110.0' | save -f Cargo.toml
    #    cargo update
        patch-file-line --file_path  'src\guess.rs' [
            { line: 26, text: '                       Type::Table(vec![' },
            { line: 29, text: '                       ].into()),' }
        ]
    }

    # if $repository == 'adevore/nu_plugin_ldap' {
    #     patch-file-line --file_path  'src\commands\search\command.rs' [
    #         { line: 34, text: '                   Type::List(Box::new(Type::Record(vec![' },
    #         { line: 38, text: '                   ].into()))),' }
    #     ]
    #     patch-file-line --file_path  'src\commands\table.rs' [
    #         { line: 42, text: '                   Type::List(Box::new(Type::Record(vec![' },
    #         { line: 46, text: '                   ].into()))),' }
    #     ]
    # }
    
    if $repository == 'panicbit/nu_plugin_lua' {
        # patch-file-line --file_path 'src/custom/plugin_value.rs' [
        #     { line: 13, text: '    #[allow(dead_code)]' }
        # ]

        # patch-file-line --file_path 'src/extensions.rs' [
        #     { line: 50, text: '#[allow(dead_code)]' },
        #     { line: 58, text: '#[allow(dead_code)]' }
        # ]

        # patch-file-line --file_path 'src/utils.rs' [
        #     { line: 12, text: '#[allow(dead_code)]' }
        # ]

    }

    if $repository == 'dead10ck/nu_plugin_duckdb' {
        cargo update -p ethnum@1.5.2 --precise 1.5.3
        # download duckdb lib duckdb-shared-libs-windows-amd64.tar.gz from https://github.com/duckdb/duckdb/releases
        let duckdb_dir = ($env.RUNNER_TEMP | path join 'duckdb-shared-libs')
        let duckdb_archive = ($env.RUNNER_TEMP | path join 'duckdb-shared-libs-windows-amd64.tar.gz')
        http get --raw https://github.com/duckdb/duckdb/releases/latest/download/duckdb-shared-libs-windows-amd64.tar.gz | save -f $duckdb_archive
        mkdir $duckdb_dir
        tar -xf $duckdb_archive -C $duckdb_dir
        for file in ['duckdb.lib' 'duckdb.dll' 'duckdb.h'] {
            if not ($duckdb_dir | path join $file | path exists) {
                error make {msg: $'DuckDB archive is missing ($file)'}
            }
        }
        $env.DUCKDB_LIB_DIR = $duckdb_dir
        $env.DUCKDB_INCLUDE_DIR = $duckdb_dir
        $env.LIB = ([$duckdb_dir ($env.LIB? | default '')] | str join ';')
        [
            $'DUCKDB_LIB_DIR=($env.DUCKDB_LIB_DIR)'
            $'DUCKDB_INCLUDE_DIR=($env.DUCKDB_INCLUDE_DIR)'
            $'LIB=($env.LIB)'
            ''
        ] | str join (char nl) | save --append $env.GITHUB_ENV
        # Make duckdb.dll available to programs run in subsequent steps.
        $"($duckdb_dir)\n" | save --append $env.GITHUB_PATH
        patch-file-line --file_path  'src\main.rs' [
            { line: 5, text: 'serve_plugin(&DuckDB::new().expect("Failed to initialize DuckDB plugin"), MsgPackSerializer)' }
        ]
        patch-file-line --file_path 'src/duckdb/mod.rs' [
            {
                line: 1
                text: ([
                    'use nu_plugin::{Plugin, PluginCommand};'
                    'use nu_plugin_polars::PolarsPlugin;'
                    'use nu_protocol::ShellError;'
                ] | str join (char nl))
            }
            { line: 6, text: '' }
            { line: 12, text: 'impl DuckDB {' }
            {
                line: 18
                text: ([
                    '}'
                    ''
                    'impl Plugin for DuckDB {'
                ] | str join (char nl))
            }
        ]
        patch-file-line --file_path 'src/duckdb/commands/into.rs' [
            { line: 4, text: 'use nu_protocol::{LabeledError, PipelineData, Signature, Span, SyntaxShape};' }
            { line: 24, text: '        let _ctrlc = engine.signals();' }
            { line: 28, text: '        let db_path_span = db_path.as_ref()' }
            { line: 29, text: '            .map(|path| path.span())' }
            {
                line: 32
                text: ([
                    '        let input_span = input.span().unwrap_or(Span::unknown());'
                    '        let _df = NuDataFrame::try_from_pipeline('
                ] | str join (char nl))
            }
            { line: 35, text: '            input_span,' }
            { line: 38, text: '        let _db = match db_path {' }
            { line: 79, text: "    fn examples(&self) -> Vec<nu_protocol::Example<'_>> {" }
        ]
    }

    if $plugin_ver == '0.118.0' {
        patch-nu-118 $repository
    }
}

# Compatibility changes for the Nushell 0.118 plugin API.
def patch-nu-118 [repository: string] {
    match $repository {
        'fdncred/nu_plugin_query_git' => {
            replace-source 'src/nushell_render.rs' r#'use chrono::{TimeZone, Utc};
'# r#''#
            replace-source 'src/nushell_render.rs' r#'let timestamp = date_time * 1_000_000_000;
                        let dt = Utc.timestamp_nanos(timestamp);
                        rec.insert(column_name, NuValue::test_date(dt.into()));'# r#'let date = nu_protocol::DateTime::from_unix_timestamp(
                            date_time, 0, nu_protocol::jiff::tz::Offset::UTC,
                        );
                        let value = date.map_or_else(
                            || NuValue::nothing(nu_protocol::Span::test_data()),
                            NuValue::test_date,
                        );
                        rec.insert(column_name, value);'#
        }
        'kiil/nu_plugin_feeds' => {
            open Cargo.toml | upsert dependencies.chrono {version: '0.4', default-features: false, features: ['std']} | save -f Cargo.toml
            replace-source 'src/main.rs' r#'fn feed_to_value(feed: Feed, span: Span) -> Value {'# r#'fn nushell_date(date: chrono::DateTime<chrono::FixedOffset>) -> Option<nu_protocol::DateTime> {
    let offset = nu_protocol::jiff::tz::Offset::from_seconds(date.offset().local_minus_utc()).ok()?;
    nu_protocol::DateTime::from_unix_timestamp(date.timestamp(), date.timestamp_subsec_nanos(), offset)
}

fn feed_date(date: chrono::DateTime<chrono::FixedOffset>, span: Span) -> Value {
    nushell_date(date).map_or_else(
        || Value::string(date.to_rfc3339(), span),
        |date| Value::date(date, span),
    )
}

fn feed_to_value(feed: Feed, span: Span) -> Value {'#
            replace-source 'src/main.rs' r#'Value::date(feed.updated, span)'# r#'feed_date(feed.updated, span)'#
            replace-source 'src/main.rs' r#'Value::date(entry.updated, span)'# r#'feed_date(entry.updated, span)'#
            replace-source 'src/main.rs' r#'Some(dt) => Value::date(dt, span),
        None => Value::nothing(span),'# r#'Some(dt) => feed_date(dt, span),
        None => Value::nothing(span),'#
            replace-source 'src/main.rs' r#'match diligent_date_parser::parse_date(&s) {'# r#'match diligent_date_parser::parse_date(&s).and_then(nushell_date) {'#
        }
        'ChristianLemer/nu_plugin_zip' => {
            replace-source 'src/write.rs' r#'/// Checks that an explicit date fits a zip's range'# r#'/// Converts a Nushell date to a ZIP wall-clock time, discarding its offset.
pub(crate) fn zip_wall_time(date: nu_protocol::DateTime) -> NaiveDateTime {
    let parts = date.parts();
    NaiveDate::from_ymd_opt(parts.year, parts.month as u32, parts.day as u32)
        .and_then(|day| day.and_hms_nano_opt(
            parts.hour as u32, parts.minute as u32, parts.second as u32, parts.nanosecond as u32,
        ))
        .expect("Nushell date has valid civil time fields")
}

/// Checks that an explicit date fits a zip's range'#
            replace-source 'src/zip_create.rs' r#'use crate::write::{check_mtime, Writer};'# r#'use crate::write::{check_mtime, zip_wall_time, Writer};'#
            replace-source 'src/zip_create.rs' r#'v.as_date()?.naive_local()'# r#'zip_wall_time(v.as_date()?)'#
            replace-source 'src/to_zip.rs' r#'use crate::write::{check_mtime, Writer};'# r#'use crate::write::{check_mtime, zip_wall_time, Writer};'#
            replace-source 'src/to_zip.rs' r#'v.as_date()?.naive_local()'# r#'zip_wall_time(v.as_date()?)'#
            replace-source 'src/to_zip.rs' r#'Some(val.naive_local())'# r#'Some(zip_wall_time(*val))'#
            replace-source 'src/to_zip.rs' r#'Value::date(given, s())'# r#'Value::date(
            nu_protocol::DateTime::from_unix_timestamp(
                given.timestamp(), given.timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::UTC,
            ).expect("date"),
            s(),
        )'#
            replace-source 'src/zip_ls.rs' r#'Value::date(local, span)'# r#'let offset = nu_protocol::jiff::tz::Offset::from_seconds(local.offset().local_minus_utc())
                .expect("chrono offset is in range");
            nu_protocol::DateTime::from_unix_timestamp(local.timestamp(), local.timestamp_subsec_nanos(), offset)
                .map_or_else(|| Value::nothing(span), |date| Value::date(date, span))'#
            replace-source 'src/zip_ls.rs' r#'modified.naive_local(),'# r#'crate::write::zip_wall_time(modified),'#
        }
        'yybit/nu_plugin_x509' => {
            replace-source 'src/gen.rs' r#'from_unix_timestamp(val.timestamp())'# r#'from_unix_timestamp(val.unix_seconds())'#
            replace-source 'src/parse.rs' r#'Value::date(chrono::DateTime::from_timestamp(crt.tbs_certificate.validity.not_before.timestamp(), 0).unwrap_or_default().into(), span)'# r#'nu_protocol::DateTime::from_unix_timestamp(crt.tbs_certificate.validity.not_before.timestamp(), 0, nu_protocol::jiff::tz::Offset::UTC).map_or_else(|| Value::nothing(span), |date| Value::date(date, span))'#
            replace-source 'src/parse.rs' r#'Value::date(chrono::DateTime::from_timestamp(crt.tbs_certificate.validity.not_after.timestamp(), 0).unwrap_or_default().into(), span)'# r#'nu_protocol::DateTime::from_unix_timestamp(crt.tbs_certificate.validity.not_after.timestamp(), 0, nu_protocol::jiff::tz::Offset::UTC).map_or_else(|| Value::nothing(span), |date| Value::date(date, span))'#
        }
        'cristianbdg/nu_plugin_cer' => {
            replace-source 'src/certificate.rs' r#'use chrono::DateTime;
'# r#''#
            replace-source 'src/certificate.rs' r#'DateTime::from_timestamp(timestamp, 0)
        .map(|datetime| datetime.into())'# r#'nu_protocol::DateTime::from_unix_timestamp(timestamp, 0, nu_protocol::jiff::tz::Offset::UTC)'#
            replace-source 'src/command.rs' r#'use chrono::Local;
'# r#''#
            replace-source 'src/command.rs' r#'Local::now().into()'# r#'nu_protocol::DateTime::now()'#
        }
        'fdncred/nu_plugin_jwalk' => {
            replace-source 'src/emit.rs' r#'use chrono::{DateTime, Local};
'# r#''#
            replace-source 'src/emit.rs' r#'Some(time) => {
            let dt: DateTime<Local> = time.into();
            Value::date(dt.into(), span)
        }'# r#'Some(time) => nu_protocol::DateTime::from_system_time(time)
            .map_or_else(|| Value::nothing(span), |dt| Value::date(dt, span)),'#
        }
        'windtail/nu_plugin_unzip' => {
            replace-source 'src/lib.rs' r#'Value::date(last_modified.into(),'# r#'Value::date(nu_protocol::DateTime::from_unix_timestamp(last_modified.fixed_offset().timestamp(), last_modified.fixed_offset().timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(last_modified.fixed_offset().offset().local_minus_utc()).expect("chrono offset is in range")).unwrap_or_default(),'#
            replace-source 'src/lib.rs' r#'Value::date(modified.into(),'# r#'Value::date(nu_protocol::DateTime::from_unix_timestamp(modified.fixed_offset().timestamp(), modified.fixed_offset().timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(modified.fixed_offset().offset().local_minus_utc()).expect("chrono offset is in range")).unwrap_or_default(),'#
        }
        'mrxiaozhuox/nu_plugin_sled' => {
            replace-source 'src/value.rs' r#'JsonValue::from(val.timestamp())'# r#'JsonValue::from(val.unix_seconds())'#
        }
        'dead10ck/nu_plugin_dns' => {
            replace-source 'src/dns/serde.rs' r#'    use chrono::TimeZone;
'# r#''#
            replace-source 'src/dns/serde.rs' r#'let datetime = match chrono::Utc.timestamp_opt(secs, 0) {
            chrono::LocalResult::None => Err(LabeledError::new("invalid time")
                .with_label(format!("Invalid time: {}", secs), input_span)),
            chrono::LocalResult::Single(dt) => Ok(dt),
            chrono::LocalResult::Ambiguous(dt1, dt2) => Err(LabeledError::new("invalid time")
                .with_label(
                    format!(
                        "Time {} produced ambiguous result: {} vs {}",
                        secs, dt1, dt2
                    ),
                    input_span,
                )),
        }?
        .fixed_offset();'# r#'let datetime = nu_protocol::DateTime::from_unix_timestamp(secs, 0, nu_protocol::jiff::tz::Offset::UTC)
            .ok_or_else(|| LabeledError::new("invalid time")
                .with_label(format!("Invalid time: {}", secs), input_span))?;'#
        }
        'lizclipse/nu_plugin_ulid' => {
            replace-source 'src/plugin.rs' r#'use chrono::{DateTime, Local, Utc};
'# r#''#
            replace-source 'src/plugin.rs' r#'Some((*val).into())'# r#'Some(val.to_system_time().ok_or_else(|| LabeledError::new("Timestamp is outside the system time range").with_label("Unsupported timestamp", input.span()))?)'#
            replace-source 'src/plugin.rs' r#'.map(|ts| ts.into()),'# r#'.map(|ts| ts.to_system_time().ok_or_else(|| LabeledError::new("Timestamp is outside the system time range").with_label("Unsupported timestamp", input.span()))).transpose()?,'#
            replace-source 'src/plugin.rs' r#'Local::now().fixed_offset()'# r#'nu_protocol::DateTime::now()'#
            replace-source 'src/plugin.rs' r#'let date: DateTime<Utc> = ulid.datetime().into();
        let date = Value::date(date.fixed_offset(), call.head);'# r#'let date = nu_protocol::DateTime::from_system_time_in_time_zone(ulid.datetime(), &nu_protocol::jiff::tz::TimeZone::UTC)
            .ok_or_else(|| LabeledError::new("ULID timestamp is out of range").with_label("Unsupported timestamp", input.span()))?;
        let date = Value::date(date, call.head);'#
        }
        'yybit/nu_plugin_compress' => {
            replace-source 'src/archive/save.rs' r#'use std::time::SystemTime;
'# r#''#
            replace-source 'src/archive/save.rs' r#'SystemTime::from(*val)'# r#'val.to_system_time().ok_or_else(|| format!("'{name}' has an unsupported modification time"))?'#
            replace-source 'src/archive/mod.rs' r#'|d| Value::date(d, span)'# r#'|d| nu_protocol::DateTime::from_unix_timestamp(d.timestamp(), d.timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(d.offset().local_minus_utc()).expect("chrono offset is in range")).map_or_else(|| Value::nothing(span), |dt| Value::date(dt, span))'#
            replace-source 'src/archive/mod.rs' r#'Some(Value::Date { val, .. }) => *val,'# r#'Some(Value::Date { val, .. }) => chrono::DateTime::from_timestamp(val.unix_seconds(), val.parts().nanosecond as u32).and_then(|dt| chrono::FixedOffset::east_opt(val.offset().seconds()).map(|offset| dt.with_timezone(&offset)))
            .ok_or_else(|| err("'modified' has an unsupported offset".into()))?,'#
        }
        'nushell-works/nu_plugin_secret' => {
            replace-source 'src/commands/contains.rs' r#'secret_date.reveal() == search_date'# r#'nu_protocol::DateTime::from_unix_timestamp(secret_date.reveal().timestamp(), secret_date.reveal().timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(secret_date.reveal().offset().local_minus_utc()).expect("chrono offset is in range")) == Some(*search_date)'#
            replace-source 'src/commands/unwrap.rs' r#'let value = Value::date(revealed, call.head);'# r#'let date = nu_protocol::DateTime::from_unix_timestamp(revealed.timestamp(), revealed.timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(revealed.offset().local_minus_utc()).expect("chrono offset is in range"))
                        .ok_or_else(|| LabeledError::new("Secret date is out of range").with_label("Unsupported date", call.head))?;
                    let value = Value::date(date, call.head);'#
            replace-source 'src/commands/wrap.rs' r#'let secret = SecretDate::new(val);'# r#'let val = chrono::DateTime::from_timestamp(val.unix_seconds(), val.parts().nanosecond as u32).and_then(|dt| chrono::FixedOffset::east_opt(val.offset().seconds()).map(|offset| dt.with_timezone(&offset)))
                            .ok_or_else(|| LabeledError::new("Secret date is out of range").with_label("Unsupported date offset", call.head))?;
                        let secret = SecretDate::new(val);'#
            replace-source 'src/commands/wrap_with.rs' r#'let secret = SecretDate::new_with_template(val, template);'# r#'let val = chrono::DateTime::from_timestamp(val.unix_seconds(), val.parts().nanosecond as u32).and_then(|dt| chrono::FixedOffset::east_opt(val.offset().seconds()).map(|offset| dt.with_timezone(&offset)))
                            .ok_or_else(|| LabeledError::new("Secret date is out of range").with_label("Unsupported date offset", call.head))?;
                        let secret = SecretDate::new_with_template(val, template);'#
            replace-source 'src/commands/wrap_with.rs' r#'Value::date(date, Span::test_data())'# r#'Value::date(nu_protocol::DateTime::from_unix_timestamp(date.timestamp(), date.timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(date.offset().local_minus_utc()).expect("chrono offset is in range")).unwrap(), Span::test_data())'#
        }
        'jxy-s/nu_plugin_windows' => {
            replace-source 'src/cert/win32.rs' r#'use chrono::Utc;
'# ''
            replace-source 'src/cert/win32.rs' 'Utc::now() > dt' 'nu_protocol::DateTime::now_utc() > dt'
            replace-source 'src/net/mod.rs' 'chrono::Utc::now().timestamp()' 'nu_protocol::DateTime::now_utc().unix_seconds()'
            replace-source 'src/complete.rs' r#'if let Some(expr) = call.call.get_flag_expr(long) {
        return extract_expr_string(expr, false, 0);
    }
    if let Some(s) = short
        && let Some(expr) = call.call.get_flag_expr(s)
    {
        return extract_expr_string(expr, false, 0);
    }
    None'# r#'let flag_expr = |name: &str| {
        call.call.named_iter().find_map(|(long, short, expr)| {
            (long.item == name || short.as_ref().is_some_and(|short| short.item == name))
                .then_some(expr.as_ref())
                .flatten()
        })
    };
    flag_expr(long).or_else(|| short.and_then(flag_expr))
        .and_then(|expr| extract_expr_string(expr, false, 0))'#
            replace-source 'src/evtx/xml.rs' r#'use chrono::{DateTime, FixedOffset};'# r#'use nu_protocol::DateTime;'#
            replace-source 'src/evtx/xml.rs' r#'Option<DateTime<FixedOffset>>'# r#'Option<DateTime>'#
            replace-source 'src/evtx/xml.rs' r#'DateTime::parse_from_rfc3339'# r#'DateTime::parse_rfc3339'#
            replace-source 'src/pe/parse.rs' r#'use chrono::{DateTime, FixedOffset, Utc};
'# r#''#
            replace-source 'src/pe/parse.rs' r#'DateTime::<Utc>::from_timestamp(ts as i64, 0)'# r#'nu_protocol::DateTime::from_unix_timestamp(ts as i64, 0, nu_protocol::jiff::tz::Offset::UTC)'#
            replace-source 'src/pe/parse.rs' 'Value::date(dt.with_timezone(&FixedOffset::east_opt(0).unwrap()), span)' 'Value::date(dt, span)'
            replace-source 'src/win_util.rs' r#'use chrono::{DateTime, FixedOffset, Utc};
'# r#''#
            replace-source 'src/win_util.rs' r#'DateTime::<Utc>::from_timestamp(total_secs, nanos)'# r#'nu_protocol::DateTime::from_unix_timestamp(total_secs, nanos, nu_protocol::jiff::tz::Offset::UTC)'#
            replace-source 'src/win_util.rs' 'Value::date(dt.with_timezone(&FixedOffset::east_opt(0).unwrap()), span)' 'Value::date(dt, span)'
            replace-source 'src/win_util.rs' r#'assert_eq!(dt.timestamp(), 0);'# r#'assert_eq!(dt.unix_seconds(), 0);'#
            replace-source 'src/net/mod.rs' r#'chrono::DateTime::from_timestamp(secs as i64, 0)'# r#'nu_protocol::DateTime::from_unix_timestamp(secs as i64, 0, nu_protocol::jiff::tz::Offset::UTC)'#
            replace-source 'src/net/mod.rs' r#'Value::date(dt.fixed_offset(), span)'# r#'Value::date(dt, span)'#
            replace-source 'src/wmi/win32.rs' r#'if let Some(dt) = parse_dmtf_datetime(s) {'# r#'if let Some(dt) = parse_dmtf_datetime(s).and_then(|dt| nu_protocol::DateTime::from_unix_timestamp(dt.timestamp(), dt.timestamp_subsec_nanos(), nu_protocol::jiff::tz::Offset::from_seconds(dt.offset().local_minus_utc()).expect("chrono offset is in range"))) {'#
        }
        'punund/nu_plugin_socket' => {
            replace-source 'src/connect.rs' r#'path_columns: vec![],});'# r#'..PipelineMetadata::default()
            });'#
        }
        'FMotalleb/nu_plugin_qr_maker' => {
            replace-source 'src/to_qr.rs' r#'fn usage(&self)'# r#'fn description(&self)'#
            replace-source 'src/main.rs' r#'impl nu_plugin::Plugin for QrPlugin {'# r#'impl nu_plugin::Plugin for QrPlugin {
    fn version(&self) -> String {
        env!("CARGO_PKG_VERSION").into()
    }'#
        }
        'Com6235/nu-plugin-http-server' => {
            open Cargo.toml
            | upsert dependencies.tokio { version: '1', features: ['full'] }
            | reject patch.crates-io.tokio
            | save -f Cargo.toml
            replace-source 'src/commands/serve.rs' r#'let signal = engine.register_signal_handler(Box::new(move |_| { let _ = tx.clone().send(true); })).unwrap();'# r#'let tx = std::sync::Mutex::new(Some(tx));
            let signal = engine.register_signal_handler(Box::new(move |_| {
                if let Ok(mut sender) = tx.lock()
                    && let Some(sender) = sender.take()
                {
                    let _ = sender.send(true);
                }
            })).unwrap();'#
        }
        _ => {}
    }
}

def replace-source [file: path, old: string, new: string] {
    let source = (open --raw $file | str replace --all "\r\n" "\n")
    let old = ($old | str replace --all "\r\n" "\n")
    let new = ($new | str replace --all "\r\n" "\n")
    if (not ($new | is-empty)) and ($source | str contains $new) { return }
    if not ($source | str contains $old) {
        error make {msg: $"Cannot find expected source in ($file): ($old)"}
    }
    $source | str replace --all $old $new | save -f $file
}

def patch-desc [file] {
     open $file | str replace --all 'fn description(&self)' 'fn usage(&self)' | save -f $file
}

def patch-file [file: string old:string new: string] {
    let src = open $file
    if ($src | find $new | is-empty) {
        print $'replace all ($old) with ($new) in file ($file)'
        $src | str replace --all $old $new | save -f $file
    }
}

def patch-file-line [
    --file_path: path,                               # The file to modify
    replacements: table<line: int, text: string>   # Table containing line numbers (1-indexed) and new text
] {
    # 1. Read the file as raw text to avoid auto-parsing, then split by newlines
    let original_lines = (open --raw $file_path | lines)
    
    # 2. Iterate through the lines and swap out text if the index matches
    let patched_lines = ($original_lines | enumerate | each {|row|
        
        # We add 1 to Nushell's 0-based index so it matches your 1-based input
        let match = ($replacements | where line == ($row.index + 1))
        
        if ($match | is-empty) {
            $row.item
        } else {
            $match | first | get text
        }
    })
    
    # 3. Join the lines back together, ensure a trailing newline, and overwrite the file
    let result = (($patched_lines | str join (char newline)) + (char newline))
    $result | save --force $file_path
    
    print $"Successfully patched ($file_path)!"
}
