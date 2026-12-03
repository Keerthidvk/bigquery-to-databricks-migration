let
    Source = GoogleBigQuery.Database([Implementation="2.0"]),
    #"databricks-migration-demo_Database" = Source{[Name="databricks-migration-demo",Kind="Database"]}[Data],
    gold_Schema = #"databricks-migration-demo_Database"{[Name="gold",Kind="Schema"]}[Data],
    fact_sales_Table = gold_Schema{[Name="fact_sales",Kind="Table"]}[Data]
in
    fact_sales_Table