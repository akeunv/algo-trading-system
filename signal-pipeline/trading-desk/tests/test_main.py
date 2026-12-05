import pytest

import trading_desk.__main__ as main


def test_paths_default_to_the_files_next_to_the_code():
    arguments = main.parse_arguments([], environ={})

    assert (arguments.config, arguments.strategies) == (main.CONFIG_PATH, main.STRATEGIES_PATH)


def test_an_option_wins_over_the_environment(tmp_path):
    option, variable = tmp_path / "option.toml", tmp_path / "variable.toml"
    option.write_text("")
    variable.write_text("")

    arguments = main.parse_arguments(["--config", str(option)], environ={"TRADING_DESK_CONFIG": str(variable)})
    from_environment = main.parse_arguments([], environ={"TRADING_DESK_CONFIG": str(variable)})

    assert (arguments.config, from_environment.config) == (option, variable)


def test_a_file_named_on_purpose_must_exist(tmp_path, capsys):
    with pytest.raises(SystemExit):
        main.parse_arguments(["--strategies", str(tmp_path / "missing.toml")], environ={})

    assert "missing.toml does not exist" in capsys.readouterr().err
