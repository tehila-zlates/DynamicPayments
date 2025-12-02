using System;
using System.Data;

namespace DynamicCalculator
{
    public class CalculationEngine
    {
        // מנוע חישוב אופטימלי
        public DataTable CalculateAll(DataTable sourceData, int targilId, string formula)
        {
            // הכנת 
            DataTable resultsBuffer = new DataTable();
            resultsBuffer.Columns.Add("data_id", typeof(int));
            resultsBuffer.Columns.Add("targil_id", typeof(int));
            resultsBuffer.Columns.Add("method", typeof(string));
            resultsBuffer.Columns.Add("result", typeof(double));

            string cleanFormula = formula;

            cleanFormula = cleanFormula.Replace("if(", "###MARKER###");

            if (cleanFormula.Contains("ABS(d - b)"))
            {
                cleanFormula = cleanFormula.Replace("ABS(d - b)", "IIF((d - b) < 0, (d - b) * -1, (d - b))");
            }


            // תרגום לסינטקס 
            cleanFormula = cleanFormula.Replace("f(", "IIF(");
            cleanFormula = cleanFormula.Replace("###MARKER###", "IIF(");
            cleanFormula = cleanFormula.Replace("==", "=");

            // שינוי שמות עמודות לאותיות גדולות כדי להתאים לטבלת הנתונים המקורית
            cleanFormula = cleanFormula.Replace("a", "A");
            cleanFormula = cleanFormula.Replace("b", "B");
            cleanFormula = cleanFormula.Replace("c", "C");
            cleanFormula = cleanFormula.Replace("d", "D");


            string tempColName = "tempResult";
            if (sourceData.Columns.Contains(tempColName))
                sourceData.Columns.Remove(tempColName);

            try
            {
                sourceData.Columns.Add(tempColName, typeof(double), cleanFormula);
            }
            catch (Exception ex)
            {
                Console.ForegroundColor = ConsoleColor.Red;
                Console.WriteLine($"Error inside C# calculation for Formula {targilId}: {ex.Message}");
                Console.ResetColor();
                return resultsBuffer;
            }

            // איסוף התוצאות 
            foreach (DataRow row in sourceData.Rows)
            {
                //null
                object rawValue = row[tempColName];
                double finalResult = (rawValue == DBNull.Value) ? 0.0 : Convert.ToDouble(rawValue);

                resultsBuffer.Rows.Add(
                    row["data_id"],
                    targilId,
                    "C# .NET Optimized",
                    finalResult
                );
            }

            // החזרת הטבלה למצבה המקורי
            if (sourceData.Columns.Contains(tempColName))
                sourceData.Columns.Remove(tempColName);

            return resultsBuffer;
        }
    }
}