SHELL := /bin/bash
.DEFAULT_GOAL := info

info:
	@echo "This is the info target"

download:
	curl -fsSL https://data.biostarhandbook.com/data/design.airway.2026.csv > design.csv	
	curl -fsSL https://data.biostarhandbook.com/data/gene_counts.airway.2026.csv > gene_counts.csv
	curl -fsSL https://data.biostarhandbook.com/rscript/edger.2026.r > src/edger.r

clean:
	rm -f design.csv gene_counts.csv src/edger.r



