# Protocol Buffers - Google's data interchange format
# Copyright 2026 Google LLC
#
# Use of this source code is governed by a BSD-style
# license that can be found in the LICENSE file or at
# https://developers.google.com/open-source/licenses/bsd

"""Analysis tests verifying MODULE.bazel flag_alias() declarations from a non-root module."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("@com_google_protobuf//bazel:cc_proto_library.bzl", "cc_proto_library")
load("@com_google_protobuf//bazel:java_lite_proto_library.bzl", "java_lite_proto_library")
load("@com_google_protobuf//bazel:java_proto_library.bzl", "java_proto_library")
load("@com_google_protobuf//bazel:proto_library.bzl", "proto_library")
load("@com_google_protobuf//bazel/common:proto_lang_toolchain_info.bzl", "ProtoLangToolchainInfo")
load("@com_google_protobuf//bazel/toolchains:proto_lang_toolchain.bzl", "proto_lang_toolchain")

def _dummy_compiler_impl(ctx):
    exe = ctx.actions.declare_file(ctx.label.name)
    ctx.actions.write(exe, "#!/bin/sh\nexit 0\n", is_executable = True)
    return [DefaultInfo(executable = exe, files = depset([exe]))]

_dummy_compiler = rule(
    implementation = _dummy_compiler_impl,
    executable = True,
)

def _has_include_source_info_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "GenProtoDescriptorSet"]
    asserts.equals(env, 1, len(actions), "Expected one GenProtoDescriptorSet action")
    if actions:
        asserts.true(
            env,
            "--include_source_info" in actions[0].argv,
            "Expected --include_source_info in argv: {}".format(actions[0].argv),
        )
    return analysistest.end(env)

def _proto_compiler_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    asserts.equals(
        env,
        "dummy_protoc",
        target[DefaultInfo].files_to_run.executable.basename,
    )
    return analysistest.end(env)

def _proto_toolchain_for_cc_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    asserts.equals(
        env,
        "CustomCcProto",
        target[ProtoLangToolchainInfo].mnemonic,
    )
    return analysistest.end(env)

def _alias_resolves_test_impl(ctx):
    # Transitioning //command_line_option:proto_toolchain_for_java{,lite} loads
    # and validates the aliased Starlark flag target even when its package is
    # not directly visible from external modules.
    env = analysistest.begin(ctx)
    return analysistest.end(env)

def _strict_public_imports_off_test_impl(ctx):
    env = analysistest.begin(ctx)
    actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "GenProtoDescriptorSet"]
    asserts.equals(env, 1, len(actions), "Expected one GenProtoDescriptorSet action")
    if actions:
        asserts.false(
            env,
            "--allowed_public_imports=" in actions[0].argv,
            "Expected --allowed_public_imports= to be omitted, got: {}".format(actions[0].argv),
        )
    return analysistest.end(env)

def _cc_header_suffixes_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)
    outputs = [f.basename for f in target[DefaultInfo].files.to_list()]
    asserts.true(
        env,
        "test.pb.h" in outputs and "test.proto.h" in outputs,
        "Expected test.pb.h and test.proto.h in outputs, got: {}".format(outputs),
    )
    return analysistest.end(env)

_experimental_proto_descriptor_sets_include_source_info_test = analysistest.make(
    _has_include_source_info_test_impl,
    config_settings = {
        "//command_line_option:experimental_proto_descriptor_sets_include_source_info": "true",
    },
)

_experimental_protoc_opts_test = analysistest.make(
    _has_include_source_info_test_impl,
    config_settings = {
        "//command_line_option:experimental_protoc_opts": ["--include_source_info"],
    },
)

_protocopt_test = analysistest.make(
    _has_include_source_info_test_impl,
    config_settings = {
        "//command_line_option:protocopt": ["--include_source_info"],
    },
)

_proto_compiler_test = analysistest.make(
    _proto_compiler_test_impl,
    config_settings = {
        "//command_line_option:proto_compiler": str(Label("//flag_alias_tests:dummy_protoc")),
    },
)

_proto_toolchain_for_cc_test = analysistest.make(
    _proto_toolchain_for_cc_test_impl,
    config_settings = {
        "//command_line_option:proto_toolchain_for_cc": str(Label("//flag_alias_tests:dummy_cc_toolchain")),
    },
)

_proto_toolchain_for_java_test = analysistest.make(
    _alias_resolves_test_impl,
    config_settings = {
        "//command_line_option:proto_toolchain_for_java": str(Label("//flag_alias_tests:dummy_java_toolchain")),
    },
)

_proto_toolchain_for_javalite_test = analysistest.make(
    _alias_resolves_test_impl,
    config_settings = {
        "//command_line_option:proto_toolchain_for_javalite": str(Label("//flag_alias_tests:dummy_javalite_toolchain")),
    },
)

_strict_public_imports_test = analysistest.make(
    _strict_public_imports_off_test_impl,
    config_settings = {
        "//command_line_option:strict_public_imports": "OFF",
    },
)

_cc_proto_library_header_suffixes_test = analysistest.make(
    _cc_header_suffixes_test_impl,
    config_settings = {
        "//command_line_option:cc_proto_library_header_suffixes": [".pb.h", ".proto.h"],
    },
)

def flag_alias_test_suite(name):
    """Defines non-root analysis tests for all protobuf MODULE.bazel flag aliases.

    Args:
      name: Name of the test_suite target.
    """
    _dummy_compiler(
        name = "dummy_protoc",
        tags = ["manual"],
    )

    proto_lang_toolchain(
        name = "dummy_cc_toolchain",
        command_line = "--cpp_out=$(OUT)",
        mnemonic = "CustomCcProto",
        tags = ["manual"],
    )

    proto_lang_toolchain(
        name = "dummy_java_toolchain",
        command_line = "--java_out=$(OUT)",
        mnemonic = "CustomJavaProto",
        tags = ["manual"],
    )

    proto_lang_toolchain(
        name = "dummy_javalite_toolchain",
        command_line = "--java_out=lite:$(OUT)",
        mnemonic = "CustomJavaLiteProto",
        tags = ["manual"],
    )

    proto_library(
        name = "test_proto",
        srcs = ["test.proto"],
        tags = ["manual"],
    )

    cc_proto_library(
        name = "test_cc_proto",
        tags = ["manual"],
        deps = [":test_proto"],
    )

    java_proto_library(
        name = "test_java_proto",
        tags = ["manual"],
        deps = [":test_proto"],
    )

    java_lite_proto_library(
        name = "test_java_lite_proto",
        tags = ["manual"],
        deps = [":test_proto"],
    )

    tests = []

    _experimental_proto_descriptor_sets_include_source_info_test(
        name = "experimental_proto_descriptor_sets_include_source_info_test",
        size = "small",
        target_under_test = ":test_proto",
    )
    tests.append(":experimental_proto_descriptor_sets_include_source_info_test")

    _experimental_protoc_opts_test(
        name = "experimental_protoc_opts_test",
        size = "small",
        target_under_test = ":test_proto",
    )
    tests.append(":experimental_protoc_opts_test")

    _protocopt_test(
        name = "protocopt_test",
        size = "small",
        target_under_test = ":test_proto",
    )
    tests.append(":protocopt_test")

    _proto_compiler_test(
        name = "proto_compiler_test",
        size = "small",
        target_under_test = "@com_google_protobuf//bazel/flags:proto_compiler",
    )
    tests.append(":proto_compiler_test")

    _proto_toolchain_for_cc_test(
        name = "proto_toolchain_for_cc_test",
        size = "small",
        target_under_test = "@com_google_protobuf//bazel/flags/cc:proto_toolchain_for_cc",
    )
    tests.append(":proto_toolchain_for_cc_test")

    _proto_toolchain_for_java_test(
        name = "proto_toolchain_for_java_test",
        size = "small",
        target_under_test = ":test_java_proto",
    )
    tests.append(":proto_toolchain_for_java_test")

    _proto_toolchain_for_javalite_test(
        name = "proto_toolchain_for_javalite_test",
        size = "small",
        target_under_test = ":test_java_lite_proto",
    )
    tests.append(":proto_toolchain_for_javalite_test")

    _strict_public_imports_test(
        name = "strict_public_imports_test",
        size = "small",
        target_under_test = ":test_proto",
    )
    tests.append(":strict_public_imports_test")

    _cc_proto_library_header_suffixes_test(
        name = "cc_proto_library_header_suffixes_test",
        size = "small",
        target_under_test = ":test_cc_proto",
    )
    tests.append(":cc_proto_library_header_suffixes_test")

    native.test_suite(
        name = name,
        tests = tests,
    )
