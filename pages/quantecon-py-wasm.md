---
title: "QuantEcon.py-wasm"
permalink: /quantecon-py-wasm/
menu_item: false
---
# QuantEcon.py-wasm

A pure-Python build of [QuantEcon.py](/quantecon-py/) for WebAssembly environments such as JupyterLite and Pyodide. Anything that works with `quantecon_wasm` is expected to work with `quantecon`, so where performance matters, use the original [QuantEcon.py](/quantecon-py/) package.

    from quantecon_wasm.markov import DiscreteDP
    aiyagari_ddp = DiscreteDP(R, Q, beta)
    results = aiyagari_ddp.solve(method='policy_iteration')

<ul class="library-links">
	<li>
		<p><a href="https://github.com/QuantEcon/QuantEcon.py-wasm"><img alt=" " src="/assets/img/library-button-code.png"></a></p>
		<p><a href="https://github.com/QuantEcon/QuantEcon.py-wasm">Code</a></p>
	</li>
	<!-- <li>
		<p><a href="http://quanteconpy.readthedocs.org/en/latest/"><img alt=" " src="/assets/img/library-button-documentation.png"></a></p>
		<p><a href="http://quanteconpy.readthedocs.org/en/latest/">Documentation</a></p>
	</li> -->
	<li>
		<p><a href="https://quanteconpy.readthedocs.io/en/latest/contributing.html"><img alt=" " src="/assets/img/library-button-contribute.png"></a></p>
		<p><a href="https://quanteconpy.readthedocs.io/en/latest/contributing.html">Contribute</a></p>
	</li>
	<li>
		<p><a href="https://github.com/QuantEcon/QuantEcon.py-wasm/issues" target="_blank"><img alt=" " src="/assets/img/library-button-issue.png"></a></p>
		<p><a href="https://github.com/QuantEcon/QuantEcon.py-wasm/issues" target="_blank">Report an Issue</a></p>
	</li>
</ul>

## Installation

Install it from [PyPI](https://pypi.org/project/quantecon_wasm/) by opening a terminal prompt and typing

    pip install quantecon_wasm

## Usage

Once `quantecon_wasm` has been installed you should be able to import it as follows:

    import quantecon_wasm as qe

You can check the version by running

    print(qe.__version__)

If your version is below what’s available on [PyPI](https://pypi.org/project/quantecon_wasm/) then it is time to upgrade. This can be done by running

    pip install --upgrade quantecon_wasm

## Contributing

QuantEcon.py-wasm mirrors [QuantEcon.py](https://github.com/QuantEcon/QuantEcon.py), so the [QuantEcon.py contributing guide](https://quanteconpy.readthedocs.io/en/latest/contributing.html) applies.
