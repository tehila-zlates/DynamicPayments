using System;
using System.Data;
using System.Diagnostics;
using DynamicCalculator;

namespace DynamicPaymentsCSharp
{
    class Program
    {
        static void Main(string[] args)
        {
            Console.WriteLine("Starting C# Dynamic Calculation Engine (Optimized ETL)...");

            // אתחול שכבות השירות
            SqlService db = new SqlService();
            CalculationEngine engine = new CalculationEngine();

            try
            {
                // ניקוי טבלאות
                db.CleanTables();

                // טעינת נתונים גולמיים
                Console.WriteLine("Loading data from SQL...");
                DataTable dataTable = db.LoadData("SELECT Data_id, A, B, C, D FROM data_t"); // שינוי: טוען Data_t במקום t_data
                Console.WriteLine($"Loaded {dataTable.Rows.Count} rows.");

                // טעינת הנוסחאות
                DataTable formulasTable = db.LoadData("SELECT Targil_id, Targil FROM targil_t"); // שינוי: טוען Targil_t

                // לולאת העיבוד
                foreach (DataRow formulaRow in formulasTable.Rows)
                {
                    int targilId = (int)formulaRow["Targil_id"];
                    string formula = formulaRow["Targil"].ToString();

                    Console.WriteLine($"\nProcessing Formula ID: {targilId} ({formula})...");

                    Stopwatch sw = Stopwatch.StartNew();

                    DataTable results = engine.CalculateAll(dataTable, targilId, formula);

                    sw.Stop();
                    double seconds = sw.Elapsed.TotalSeconds;

                    // שמירת התוצאות
                    db.SaveResultsBulk(results);

                    // תיעוד ביצועים
                    db.LogTime(targilId, "C# .NET Optimized", seconds);

                    Console.WriteLine($"Finished! Time: {seconds:F3} seconds.");
                }

                Console.WriteLine("\nAll Done!");
            }
            catch (Exception ex)
            {
                Console.WriteLine("Critical Error: " + ex.Message);
            }

            Console.ReadLine();
        }
    }
}