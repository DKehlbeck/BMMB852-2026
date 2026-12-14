SHELL := /bin/bash

download:
	curl -fsSL https://data.biostarhandbook.com/data/design.airway.2026.csv > design.csv	
	curl -fsSL https://data.biostarhandbook.com/data/gene_counts.airway.2026.csv > gene_counts.csv
	curl -fsSL https://data.biostarhandbook.com/rscript/edger.2026.r > src/edger.r
	Rscript src/edger.r

enrichment:
	Rscript src/enrich.r

plots:
	Rscript src/GOdotplot.r
	Rscript src/heatmap.r
	Rscript src/chordplot.r



