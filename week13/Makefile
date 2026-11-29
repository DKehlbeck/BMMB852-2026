download:
	mkdir -p src
	curl -fsSL https://data.biostarhandbook.com/rscript/simulate_counts.2026.r > src/simulate_counts.r
	curl -fsSL https://data.biostarhandbook.com/rscript/edger.2026.r > src/edger.r
	curl -fsSL https://data.biostarhandbook.com/rscript/deseq2.2026.r > src/deseq2.r
	Rscript src/simulate_counts.r

summarize_deg: src/summarize_deg.r edger.csv deseq2.csv
	Rscript src/summarize_deg.r edger.csv deg_summary.csv
	Rscript src/summarize_deg.r deseq2.csv deg_summary.csv



