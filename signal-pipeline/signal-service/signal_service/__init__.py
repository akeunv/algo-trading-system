"""Turns closed candles from a market data feed into signals for the trading desk.

The package has four layers, and tests/test_layers.py checks what each one may import:

- core: the framework. It imports only the standard library.
- strategies: the strategy plugins. They import only the core and the standard library.
- feeds: where the candles come from, such as a replay file or the MetaTrader 5 terminal.
- senders: where the signals are sent, such as the trading desk.

Feeds and senders import the core and their own third-party packages, but not the strategies or
each other. settings.py and __main__.py put the layers together.
"""
