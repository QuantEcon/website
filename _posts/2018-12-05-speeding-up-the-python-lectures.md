---
layout: post
title: "Speeding up the Python Lectures"
author: Natasha Watkins
excerpt: QuantEcon has been working to speed up the Python lectures with the help of just-in-time compilation from Numba.
tag: [lectures]
---

*Archived: QuantEcon Notes closed in February 2025, and its notebooks moved to the [notebook-gallery repository](https://github.com/QuantEcon/notebook-gallery) ([announcement](/2025/02/11/notes.html)).*

QuantEcon has been working to speed up the Python lectures with the help of just-in-time compilation from [Numba](http://numba.pydata.org/). Just-in-time (jit) compilation allows code to be compiled on the fly - a flexible combination of ahead-of-time compilation and interpretation (standard Python is interpreted).

By jitting the lectures, we've seen speed improvements of about 1 to 2 orders of magnitude. A discussion of the benefits of Numba with Python is in the QuantEcon Notes notebook "No, Python is Not Too Slow for Computational Economics".

The majority of jitted lectures use fixed point iteration to find the model's solution, some examples include [The Stochastic Optimal Growth Model](https://python.quantecon.org/), [The Lucas Asset Model](https://python-advanced.quantecon.org/lucas_model.html) and [Search With Learning](https://python.quantecon.org/odu.html).

Thanks to [Natasha Watkins](https://github.com/natashawatkins) for work on this improvement.

![QuantEcon pre-doc Natasha Watkins](/assets/img/2017-06-14-13.39.40.jpg)