using System;
using System.Data;
using System.Data.SqlClient;
using System.Data.SqlClient;

namespace DynamicCalculator

{
    public class SqlService
    {
        private string _connectionString = "Server=DESKTOP-2MNNMV5\\SQLEXPRESS;Database=DynamicPaymentsD_B;Trusted_Connection=True;TrustServerCertificate=True";
        private const string METHOD_NAME = "C# .NET Optimized";
        // שליפת נתונים לזיכרון
        public DataTable LoadData(string query)
        {
            DataTable dt = new DataTable();
            using (SqlConnection conn = new SqlConnection(_connectionString))
            {
                conn.Open();
                using (SqlDataAdapter adapter = new SqlDataAdapter(query, conn))
                {
                    adapter.Fill(dt);
                }
            }
            return dt;
        }

        public void SaveResultsBulk(DataTable resultsTable)
        {
            using (SqlConnection conn = new SqlConnection(_connectionString))
            {
                conn.Open();
                using (SqlBulkCopy bulkCopy = new SqlBulkCopy(conn))
                {
                    bulkCopy.DestinationTableName = "results_t";

                    bulkCopy.ColumnMappings.Clear();

                    bulkCopy.ColumnMappings.Add("data_id", "data_id");
                    bulkCopy.ColumnMappings.Add("targil_id", "targil_id");
                    bulkCopy.ColumnMappings.Add("method", "method");
                    bulkCopy.ColumnMappings.Add("result", "result");

                    try
                    {
                        bulkCopy.WriteToServer(resultsTable);
                    }
                    catch (Exception ex)
                    {
                        // הוספת טיפול בשגיאות מפורט יותר כדי לזהות בעיות מיפוי/מפתח זר
                        Console.ForegroundColor = ConsoleColor.Red;
                        Console.WriteLine("DB Error (Bulk Copy - FAILED TO WRITE): " + ex.Message);

                        Console.WriteLine("DataTable Columns (Source):");
                        foreach (DataColumn col in resultsTable.Columns)
                        {
                            Console.WriteLine($"\t- {col.ColumnName}");
                        }

                        Console.ResetColor();
                    }
                }
            }
        }

        // תיעוד זמני ריצה לטבלת הלוג
        public void LogTime(int targilId, string method, double seconds)
        {
            using (SqlConnection conn = new SqlConnection(_connectionString))
            {
                conn.Open();
                string query = "INSERT INTO log_t (Targil_id, Method, Time_run) VALUES (@tid, @method, @time)";
                using (SqlCommand cmd = new SqlCommand(query, conn))
                {
                    cmd.Parameters.AddWithValue("@tid", targilId);
                    cmd.Parameters.AddWithValue("@method", method);
                    cmd.Parameters.AddWithValue("@time", seconds);
                    cmd.ExecuteNonQuery();
                }
            }
        }

        public void CleanTables()
        {
            using (SqlConnection conn = new SqlConnection(_connectionString))
            {
                try
                {
                    conn.Open();

                    string deleteQuery = $@"
                DELETE FROM results_t WHERE Method = '{METHOD_NAME}';
                DELETE FROM log_t WHERE Method = '{METHOD_NAME}';
            ";

                    using (SqlCommand cmd = new SqlCommand(deleteQuery, conn))
                    {
                        cmd.ExecuteNonQuery();
                    }
                    Console.WriteLine($"Cleaned previous results for method: {METHOD_NAME}.");
                }
                catch (Exception ex)
                {
                    Console.WriteLine($"DB Error (Clean): {ex.Message}");
                }
            }
        }
    }
}
