use axum::{
    extract::{Path, State},
    http::StatusCode,
    response::{Html, IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use chrono::NaiveDate;
use serde::{Deserialize, Serialize};
use serde_json::json;
use sqlx::{mysql::MySqlPoolOptions, FromRow, MySql, MySqlPool, Transaction};
use tokio::net::TcpListener;

const INDEX_HTML: &str = include_str!("../static/index.html");

#[derive(Clone)]
struct AppState {
    pool: MySqlPool,
}

#[derive(Debug)]
struct ApiError {
    status: StatusCode,
    message: String,
}

impl ApiError {
    fn bad_request(message: impl Into<String>) -> Self {
        Self {
            status: StatusCode::BAD_REQUEST,
            message: message.into(),
        }
    }

    fn internal(error: impl std::fmt::Display) -> Self {
        Self {
            status: StatusCode::INTERNAL_SERVER_ERROR,
            message: error.to_string(),
        }
    }
}

impl From<sqlx::Error> for ApiError {
    fn from(error: sqlx::Error) -> Self {
        Self::internal(error)
    }
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        (self.status, Json(json!({ "error": self.message }))).into_response()
    }
}

#[derive(Debug, Serialize, FromRow)]
struct Equipment {
    equipment_id: i32,
    equipment_name: String,
    category_name: String,
    asset_tag: String,
    equipment_condition: String,
    availability_status: String,
}

#[derive(Debug, Serialize, FromRow)]
struct Borrower {
    borrower_id: i32,
    borrower_name: String,
}

#[derive(Debug, Serialize, FromRow)]
struct Staff {
    staff_id: i32,
    staff_name: String,
}

#[derive(Debug, Serialize, FromRow)]
struct Checkout {
    checkout_id: i32,
    borrower_id: i32,
    borrower_name: String,
    equipment_id: i32,
    equipment_name: String,
    asset_tag: String,
    checkout_date: NaiveDate,
    due_date: NaiveDate,
    is_overdue: i8,
}

#[derive(Debug, Serialize, FromRow)]
struct Reservation {
    reservation_id: i32,
    borrower_name: String,
    equipment_name: String,
    requested_start: NaiveDate,
    requested_end: NaiveDate,
    reservation_status: String,
}

#[derive(Debug, Deserialize)]
struct NewCheckout {
    borrower_id: i32,
    equipment_id: i32,
    staff_id: i32,
    due_date: NaiveDate,
}

#[derive(Debug, Deserialize)]
struct ReturnRequest {
    return_condition: String,
}

async fn index() -> Html<&'static str> {
    Html(INDEX_HTML)
}

async fn list_equipment(
    State(state): State<AppState>,
) -> Result<Json<Vec<Equipment>>, ApiError> {
    let equipment = sqlx::query_as::<_, Equipment>(
        r#"
        SELECT
            e.EquipmentID AS equipment_id,
            e.EquipmentName AS equipment_name,
            ec.CategoryName AS category_name,
            e.AssetTag AS asset_tag,
            e.EquipmentCondition AS equipment_condition,
            e.AvailabilityStatus AS availability_status
        FROM EQUIPMENT AS e
        JOIN EQUIPMENT_CATEGORY AS ec ON ec.CategoryID = e.CategoryID
        ORDER BY ec.CategoryName, e.EquipmentName
        "#,
    )
    .fetch_all(&state.pool)
    .await?;

    Ok(Json(equipment))
}

async fn list_borrowers(
    State(state): State<AppState>,
) -> Result<Json<Vec<Borrower>>, ApiError> {
    let borrowers = sqlx::query_as::<_, Borrower>(
        r#"
        SELECT
            BorrowerID AS borrower_id,
            CONCAT(FirstName, ' ', LastName) AS borrower_name
        FROM BORROWER
        ORDER BY LastName, FirstName
        "#,
    )
    .fetch_all(&state.pool)
    .await?;

    Ok(Json(borrowers))
}

async fn list_staff(State(state): State<AppState>) -> Result<Json<Vec<Staff>>, ApiError> {
    let staff = sqlx::query_as::<_, Staff>(
        r#"
        SELECT StaffID AS staff_id, StaffName AS staff_name
        FROM STAFF
        ORDER BY StaffName
        "#,
    )
    .fetch_all(&state.pool)
    .await?;

    Ok(Json(staff))
}

async fn list_checkouts(
    State(state): State<AppState>,
) -> Result<Json<Vec<Checkout>>, ApiError> {
    let checkouts = sqlx::query_as::<_, Checkout>(
        r#"
        SELECT
            c.CheckoutID AS checkout_id,
            b.BorrowerID AS borrower_id,
            CONCAT(b.FirstName, ' ', b.LastName) AS borrower_name,
            e.EquipmentID AS equipment_id,
            e.EquipmentName AS equipment_name,
            e.AssetTag AS asset_tag,
            c.CheckoutDate AS checkout_date,
            c.DueDate AS due_date,
            CASE WHEN c.DueDate < CURRENT_DATE THEN 1 ELSE 0 END AS is_overdue
        FROM CHECKOUT AS c
        JOIN BORROWER AS b ON b.BorrowerID = c.BorrowerID
        JOIN EQUIPMENT AS e ON e.EquipmentID = c.EquipmentID
        WHERE c.ReturnDate IS NULL
        ORDER BY c.DueDate, borrower_name
        "#,
    )
    .fetch_all(&state.pool)
    .await?;

    Ok(Json(checkouts))
}

async fn list_reservations(
    State(state): State<AppState>,
) -> Result<Json<Vec<Reservation>>, ApiError> {
    let reservations = sqlx::query_as::<_, Reservation>(
        r#"
        SELECT
            r.ReservationID AS reservation_id,
            CONCAT(b.FirstName, ' ', b.LastName) AS borrower_name,
            e.EquipmentName AS equipment_name,
            r.RequestedStart AS requested_start,
            r.RequestedEnd AS requested_end,
            r.ReservationStatus AS reservation_status
        FROM RESERVATION AS r
        JOIN BORROWER AS b ON b.BorrowerID = r.BorrowerID
        JOIN EQUIPMENT AS e ON e.EquipmentID = r.EquipmentID
        ORDER BY r.RequestedStart, r.ReservationID
        "#,
    )
    .fetch_all(&state.pool)
    .await?;

    Ok(Json(reservations))
}

async fn create_checkout(
    State(state): State<AppState>,
    Json(request): Json<NewCheckout>,
) -> Result<StatusCode, ApiError> {
    let today = chrono::Utc::now().date_naive();
    if request.due_date <= today {
        return Err(ApiError::bad_request("Due date must be later than today."));
    }

    let mut transaction = state.pool.begin().await?;

    let status = sqlx::query_scalar::<_, String>(
        "SELECT AvailabilityStatus FROM EQUIPMENT WHERE EquipmentID = ? FOR UPDATE",
    )
    .bind(request.equipment_id)
    .fetch_optional(&mut *transaction)
    .await?;

    match status.as_deref() {
        None => return Err(ApiError::bad_request("Equipment item was not found.")),
        Some("Available") => {}
        Some(_) => return Err(ApiError::bad_request("That equipment is not available.")),
    }

    let active_count = sqlx::query_scalar::<_, i64>(
        "SELECT COUNT(*) FROM CHECKOUT WHERE EquipmentID = ? AND ReturnDate IS NULL",
    )
    .bind(request.equipment_id)
    .fetch_one(&mut *transaction)
    .await?;

    if active_count > 0 {
        return Err(ApiError::bad_request(
            "That equipment already has an active checkout.",
        ));
    }

    let checkout_id = sqlx::query_scalar::<_, i32>(
        "SELECT COALESCE(MAX(CheckoutID), 5000) + 1 FROM CHECKOUT FOR UPDATE",
    )
    .fetch_one(&mut *transaction)
    .await?;

    sqlx::query(
        r#"
        INSERT INTO CHECKOUT
            (CheckoutID, BorrowerID, EquipmentID, StaffID, CheckoutDate, DueDate)
        VALUES (?, ?, ?, ?, CURRENT_DATE, ?)
        "#,
    )
    .bind(checkout_id)
    .bind(request.borrower_id)
    .bind(request.equipment_id)
    .bind(request.staff_id)
    .bind(request.due_date)
    .execute(&mut *transaction)
    .await?;

    sqlx::query("UPDATE EQUIPMENT SET AvailabilityStatus = 'Checked Out' WHERE EquipmentID = ?")
        .bind(request.equipment_id)
        .execute(&mut *transaction)
        .await?;

    transaction.commit().await?;
    Ok(StatusCode::CREATED)
}

async fn return_checkout(
    State(state): State<AppState>,
    Path(checkout_id): Path<i32>,
    Json(request): Json<ReturnRequest>,
) -> Result<StatusCode, ApiError> {
    let valid_conditions = ["Excellent", "Good", "Fair", "Damaged"];
    if !valid_conditions.contains(&request.return_condition.as_str()) {
        return Err(ApiError::bad_request("Invalid return condition."));
    }

    let mut transaction: Transaction<'_, MySql> = state.pool.begin().await?;
    let equipment_id = sqlx::query_scalar::<_, i32>(
        "SELECT EquipmentID FROM CHECKOUT WHERE CheckoutID = ? AND ReturnDate IS NULL FOR UPDATE",
    )
    .bind(checkout_id)
    .fetch_optional(&mut *transaction)
    .await?;

    let Some(equipment_id) = equipment_id else {
        return Err(ApiError::bad_request("Active checkout was not found."));
    };

    sqlx::query(
        "UPDATE CHECKOUT SET ReturnDate = CURRENT_DATE, ReturnCondition = ? WHERE CheckoutID = ?",
    )
    .bind(&request.return_condition)
    .bind(checkout_id)
    .execute(&mut *transaction)
    .await?;

    sqlx::query("UPDATE EQUIPMENT SET AvailabilityStatus = 'Available' WHERE EquipmentID = ?")
        .bind(equipment_id)
        .execute(&mut *transaction)
        .await?;

    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    dotenvy::dotenv().ok();

    let database_url = std::env::var("DATABASE_URL")
        .map_err(|_| anyhow::anyhow!("DATABASE_URL is missing. Copy .env.example to .env."))?;
    let app_addr = std::env::var("APP_ADDR").unwrap_or_else(|_| "127.0.0.1:3000".to_owned());

    let pool = MySqlPoolOptions::new()
        .max_connections(5)
        .connect(&database_url)
        .await?;

    let state = AppState { pool };
    let app = Router::new()
        .route("/", get(index))
        .route("/api/equipment", get(list_equipment))
        .route("/api/borrowers", get(list_borrowers))
        .route("/api/staff", get(list_staff))
        .route("/api/checkouts", get(list_checkouts).post(create_checkout))
        .route("/api/checkouts/{checkout_id}/return", post(return_checkout))
        .route("/api/reservations", get(list_reservations))
        .with_state(state);

    let listener = TcpListener::bind(&app_addr).await?;
    println!("Equipment app running at http://{app_addr}");
    axum::serve(listener, app).await?;

    Ok(())
}
