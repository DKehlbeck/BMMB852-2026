SHELL := /bin/bash

download:
	mkdir -p src
	curl -fsSL https://data.biostarhandbook.com/rscript/simulate_counts.2026.r > src/simulate_counts.r
	curl -fsSL https://data.biostarhandbook.com/rscript/edger.2026.r > src/edger.r
	curl -fsSL https://data.biostarhandbook.com/rscript/deseq2.2026.r > src/deseq2.r
	Rscript src/simulate_counts.r

expression:
	Rscript src/edger.r -c simulated_counts.csv -d simulated_design.csv
	Rscript src/deseq2.r -d simulated_design.csv -c simulated_counts.csv

summarize_deg: src/summarize_deg.r edger.csv deseq2.csv
	Rscript src/summarize_deg.r edger.csv deg_summary.csv
	Rscript src/summarize_deg.r deseq2.csv deg_summary.csv

combine_deg: src/combine_deg.py edger.csv deseq2.csv
	cmd.exe /c py src/combine_deg.py

all: download expression summarize_deg combine_deg