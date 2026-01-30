module grading_system::grading_system;

use std::string::String;

// Sui modules
use sui::event;
use sui::package;
use sui::table::{Self as table, Table};
use sui::vec_set::{Self as vec_set, VecSet};
use sui::display;

// ================================================================
// =========================== ERRORS ==============================
// ================================================================

const EStudentAlreadyRegistered: u64 = 200;
const ENotAdmin: u64 = 300;
const ENotApprovedInstructor: u64 = 301;
const ECourseNotFound: u64 = 302;
const EInvalidGrade: u64 = 303;
const ENoExistingGrade: u64 = 304;
const EStudentNotRegistered: u64 = 305;
const EInstructorNotAssignedToCourse: u64 = 306;
const EStudentNotEnrolled: u64 = 307;

// ================================================================
// =========================== CONSTANTS ===========================
// ================================================================

const MAX_GRADE: u8 = 100;

// ================================================================
// =========================== STRUCTS =============================
// ================================================================

public struct School has key, store {
    id: UID,
    name: String,
    admin: address,
    approved_instructors: VecSet<address>,
    students: VecSet<address>,
    courses: Table<u64, Course>,
    next_course_id: u64,
    enrollments: Table<u64, VecSet<address>>,
}


public struct Course has store {
    course_id: u64,
    title: String,
    ects: u8,
    active: bool,
    instructors: VecSet<address>,
}


public struct AdminCap has key, store {
    id: UID,
}

/// Transcript is owned by ONE student address (profile/proof of registration).
/// Grades are stored in the shared Gradebook.
public struct Transcript has key, store {
    id: UID,
    student: address,
}

public struct GradeEntry has store {
    grade: u8,
    instructor: address,
    note: String,
    kind: u8,
}

/// Table key: (student, course_id)
public struct RecordKey has copy, drop, store {
    student: address,
    course_id: u64,
}

/// Official shared grade storage 
public struct Gradebook has key, store {
    id: UID,
    records: Table<RecordKey, vector<GradeEntry>>,
}

// ================================================================
// ============================ EVENTS =============================
// ================================================================

/// Emitted when a student registers and receives their Transcript object.
public struct StudentRegistered has copy, drop {
    student: address,
    transcript_id: ID,
}

/// Emitted when admin creates a new course.
public struct CourseCreated has copy, drop {
    course_id: u64,
    title: String,
    ects: u8,
    created_by: address,
}

/// Emitted when admin approves a professor (instructor).
public struct InstructorApproved has copy, drop {
    instructor: address,
    approved_by: address,
}

/// Emitted when a grade entry is added (original OR correction).
public struct GradeSubmitted has copy, drop {
    student: address,
    gradebook_id: ID,
    course_id: u64,
    grade: u8,
    instructor: address,
    kind: u8,
}

// ================================================================
// ===================== PACKAGE INITIALIZATION ====================
// ================================================================

/// One-Time Witness (OTW) for this package.
/// Used to claim the Publisher during init().
public struct GRADING_SYSTEM has drop {}

fun record_key(student: address, course_id: u64): RecordKey {
    RecordKey { student, course_id }
}

/// init() runs once, when the package is published.
/// It creates:
/// 1) School (shared object)
/// 2) Gradebook (shared object)
/// 3) AdminCap (owned object)
/// 4) Publisher (owned object)
fun init(otw: GRADING_SYSTEM, ctx: &mut TxContext) {
    let sender = ctx.sender();

    // Create the School object (shared registry)
    let school = School {
        id: object::new(ctx),
        name: b"College Grading System".to_string(),
        admin: sender,
        approved_instructors: vec_set::empty<address>(),
        students: vec_set::empty<address>(),
        courses: table::new<u64, Course>(ctx),
        next_course_id: 1,
        enrollments: table::new<u64, VecSet<address>>(ctx),
    };

    // Create the Gradebook shared object (official grade storage)
    let gradebook = Gradebook {
        id: object::new(ctx),
        records: table::new<RecordKey, vector<GradeEntry>>(ctx),
    };

    transfer::share_object(school);
    transfer::share_object(gradebook);

    let admin_cap = AdminCap { id: object::new(ctx) };
    transfer::public_transfer(admin_cap, sender);

        // Claim Publisher using OTW (required for Display)
    let publisher = package::claim(otw, ctx);

    // -------------------------------
    // Display for School
    // -------------------------------
    let mut school_display = display::new<School>(&publisher, ctx);
    display::add(&mut school_display, b"name".to_string(), b"{name}".to_string());
    display::add(&mut school_display, b"description".to_string(), b"School registry for courses, students, and instructors.".to_string());
    display::add(&mut school_display, b"admin".to_string(), b"{admin}".to_string());
    display::update_version(&mut school_display);
    transfer::public_transfer(school_display, sender);

    // -------------------------------
    // Display for Transcript
    // -------------------------------
    let mut transcript_display = display::new<Transcript>(&publisher, ctx);
    display::add(&mut transcript_display, b"name".to_string(), b"Student Transcript".to_string());
    display::add(&mut transcript_display, b"description".to_string(), b"Proof of student registration; grades are stored in the Gradebook.".to_string());
    display::add(&mut transcript_display, b"student".to_string(), b"{student}".to_string());
    display::update_version(&mut transcript_display);
    transfer::public_transfer(transcript_display, sender);

    // -------------------------------
    // Display for Gradebook
    // -------------------------------
    let mut gradebook_display = display::new<Gradebook>(&publisher, ctx);
    display::add(&mut gradebook_display, b"name".to_string(), b"Official Gradebook".to_string());
    display::add(&mut gradebook_display, b"description".to_string(), b"Shared object storing append-only grade history per (student, course).".to_string());
    display::update_version(&mut gradebook_display);
    transfer::public_transfer(gradebook_display, sender);

    // Transfer Publisher to deployer address (as required)
    transfer::public_transfer(publisher, sender);

}

// ================================================================
// ======================= STUDENT FUNCTIONS =======================
// ================================================================

#[allow(lint(self_transfer))]
public fun register_student(school: &mut School, ctx: &mut TxContext) {
    let sender = ctx.sender();

    assert!(
        !vec_set::contains(&school.students, &sender),
        EStudentAlreadyRegistered
    );

    vec_set::insert(&mut school.students, sender);

    let transcript = Transcript {
        id: object::new(ctx),
        student: sender,
    };

    event::emit(StudentRegistered {
        student: sender,
        transcript_id: object::id(&transcript),
    });

    transfer::public_transfer(transcript, sender);
}

public fun enroll_in_course(school: &mut School, course_id: u64, ctx: &TxContext) {
    let student = ctx.sender();

    assert!(vec_set::contains(&school.students, &student), EStudentNotRegistered);
    assert!(table::contains(&school.courses, course_id), ECourseNotFound);

    if (!table::contains(&school.enrollments, course_id)) {
        let mut set = vec_set::empty<address>();
        vec_set::insert(&mut set, student);
        table::add(&mut school.enrollments, course_id, set);
    } else {
        let set_ref = table::borrow_mut(&mut school.enrollments, course_id);
        vec_set::insert(set_ref, student);
    };
}

// ================================================================
// ======================== ADMIN FUNCTIONS =======================
// ================================================================

public fun create_course(_admin: &AdminCap,school: &mut School,title: String,ects: u8,ctx: &TxContext): u64 {
    let sender = ctx.sender();
    assert!(sender == school.admin, ENotAdmin);

    let course_id = school.next_course_id;
    school.next_course_id = course_id + 1;

    let course = Course {
        course_id,
        title,
        ects,
        active: true,
        instructors: vec_set::empty<address>(),
    };

    table::add(&mut school.courses, course_id, course);

    event::emit(CourseCreated {
        course_id,
        title: table::borrow(&school.courses, course_id).title,
        ects: table::borrow(&school.courses, course_id).ects,
        created_by: sender,
    });

    course_id
}

public fun approve_instructor( _admin: &AdminCap, school: &mut School,instructor: address,ctx: &TxContext) {
    let sender = ctx.sender();
    assert!(sender == school.admin, ENotAdmin);

    vec_set::insert(&mut school.approved_instructors, instructor);

    event::emit(InstructorApproved { instructor, approved_by: sender });
}

public fun revoke_instructor(_admin: &AdminCap,school: &mut School,instructor: address,ctx: &TxContext) {
    let sender = ctx.sender();
    assert!(sender == school.admin, ENotAdmin);

    if (vec_set::contains(&school.approved_instructors, &instructor)) {
        vec_set::remove(&mut school.approved_instructors, &instructor);
    };
}

public fun assign_instructor_to_course(_admin: &AdminCap,school: &mut School,course_id: u64,instructor: address,ctx: &TxContext) {
    let sender = ctx.sender();
    assert!(sender == school.admin, ENotAdmin);

    assert!(table::contains(&school.courses, course_id), ECourseNotFound);

    assert!(
        vec_set::contains(&school.approved_instructors, &instructor),
        ENotApprovedInstructor
    );

    let course_ref = table::borrow_mut(&mut school.courses, course_id);
    vec_set::insert(&mut course_ref.instructors, instructor);
}


public fun remove_instructor_from_course(_admin: &AdminCap,school: &mut School,course_id: u64,instructor: address,ctx: &TxContext) {
    let sender = ctx.sender();
    assert!(sender == school.admin, ENotAdmin);

    assert!(table::contains(&school.courses, course_id), ECourseNotFound);

    let course_ref = table::borrow_mut(&mut school.courses, course_id);
    if (vec_set::contains(&course_ref.instructors, &instructor)) {
        vec_set::remove(&mut course_ref.instructors, &instructor);
    };
}

// ================================================================
// ====================== INSTRUCTOR FUNCTIONS =====================
// ================================================================

/// Submits a grade (original entry) into the shared Gradebook.
/// - Instructor must be assigned to the course
/// - Student must be enrolled in the course
public fun submit_grade(school: &School,gradebook: &mut Gradebook,student: address,course_id: u64,grade: u8,note: String,ctx: &TxContext) {
    let instructor = ctx.sender();

    assert!(
        vec_set::contains(&school.approved_instructors, &instructor),
        ENotApprovedInstructor
    );

    // student must be registered
    assert!(vec_set::contains(&school.students, &student), EStudentNotRegistered);

    // course must exist
    assert!(table::contains(&school.courses, course_id), ECourseNotFound);

    // instructor must be assigned to this course
    let course_ref = table::borrow(&school.courses, course_id);
    assert!(
        vec_set::contains(&course_ref.instructors, &instructor),
        EInstructorNotAssignedToCourse
    );

    // student must be enrolled in this course
    assert!(is_student_enrolled(school, student, course_id), EStudentNotEnrolled);

    // grade must be valid
    assert!(grade <= MAX_GRADE, EInvalidGrade);

    let entry = GradeEntry { grade, instructor, note, kind: 0 };

    let key = record_key(student, course_id);

    if (!table::contains(&gradebook.records, key)) {
        let mut v = vector::empty<GradeEntry>();
        vector::push_back(&mut v, entry);
        table::add(&mut gradebook.records, key, v);
    } else {
        let v_ref = table::borrow_mut(&mut gradebook.records, key);
        vector::push_back(v_ref, entry);
    };

    event::emit(GradeSubmitted {
        student,
        gradebook_id: object::id(gradebook),
        course_id,
        grade,
        instructor,
        kind: 0,
    });
}

/// Corrects a grade (correction entry) in the shared Gradebook.
/// - Instructor must be assigned to the course
/// - Student must be enrolled in the course
public fun correct_grade(school: &School,gradebook: &mut Gradebook,student: address,course_id: u64,new_grade: u8,note: String,ctx: &TxContext) {
    let instructor = ctx.sender();

    assert!(
        vec_set::contains(&school.approved_instructors, &instructor),
        ENotApprovedInstructor
    );

    assert!(vec_set::contains(&school.students, &student), EStudentNotRegistered);

    assert!(table::contains(&school.courses, course_id), ECourseNotFound);

    // instructor must be assigned to this course
    let course_ref = table::borrow(&school.courses, course_id);
    assert!(
        vec_set::contains(&course_ref.instructors, &instructor),
        EInstructorNotAssignedToCourse
    );

    // student must be enrolled
    assert!(is_student_enrolled(school, student, course_id), EStudentNotEnrolled);

    assert!(new_grade <= MAX_GRADE, EInvalidGrade);

    let key = record_key(student, course_id);
    assert!(table::contains(&gradebook.records, key), ENoExistingGrade);

    let entry = GradeEntry { grade: new_grade, instructor, note, kind: 1 };

    let v_ref = table::borrow_mut(&mut gradebook.records, key);
    vector::push_back(v_ref, entry);

    event::emit(GradeSubmitted {
        student,
        gradebook_id: object::id(gradebook),
        course_id,
        grade: new_grade,
        instructor,
        kind: 1,
    });
}

// ================================================================
// ============================ GETTERS ============================
// ================================================================

public fun is_student_enrolled(school: &School, student: address, course_id: u64): bool {
    if (!table::contains(&school.enrollments, course_id)) {
        return false
    };
    let set_ref = table::borrow(&school.enrollments, course_id);
    vec_set::contains(set_ref, &student)
}

public fun get_latest_grade(gradebook: &Gradebook, student: address, course_id: u64): Option<u8> {
    let key = record_key(student, course_id);

    if (!table::contains(&gradebook.records, key)) {
        return option::none<u8>()
    };

    let grades = table::borrow(&gradebook.records, key);
    let len = vector::length(grades);

    if (len == 0) {
        return option::none<u8>()
    };

    let last = vector::borrow(grades, len - 1);
    option::some<u8>(last.grade)
}

public fun is_student_registered(school: &School, student: address): bool {
    vec_set::contains(&school.students, &student)
}

public fun is_instructor_approved(school: &School, instructor: address): bool {
    vec_set::contains(&school.approved_instructors, &instructor)
}

public fun course_exists(school: &School, course_id: u64): bool {
    table::contains(&school.courses, course_id)
}

public fun get_grade_history_len(gradebook: &Gradebook, student: address, course_id: u64): u64 {
    let key = record_key(student, course_id);

    if (!table::contains(&gradebook.records, key)) {
        return 0
    };

    let grades = table::borrow(&gradebook.records, key);
    vector::length(grades)
}

public fun get_transcript_student(t: &Transcript): address {
    t.student
}

// ================================================================
// ======================== TEST HELPERS ===========================
// ================================================================
#[test_only]

public fun create_school_for_test(ctx: &mut TxContext): (School, Gradebook, AdminCap) {
    let admin = ctx.sender();

    let school = School {
        id: object::new(ctx),
        name: b"Test School".to_string(),
        admin,
        approved_instructors: vec_set::empty<address>(),
        students: vec_set::empty<address>(),
        courses: table::new<u64, Course>(ctx),
        next_course_id: 1,
        enrollments: table::new<u64, VecSet<address>>(ctx),
    };

    let gradebook = Gradebook {
        id: object::new(ctx),
        records: table::new<RecordKey, vector<GradeEntry>>(ctx),
    };

    let admin_cap = AdminCap { id: object::new(ctx) };
    (school, gradebook, admin_cap)
}

#[test_only]
public fun register_student_and_return(school: &mut School, ctx: &mut TxContext): Transcript {
    let sender = ctx.sender();

    assert!(
        !vec_set::contains(&school.students, &sender),
        EStudentAlreadyRegistered
    );

    vec_set::insert(&mut school.students, sender);

    Transcript {
        id: object::new(ctx),
        student: sender,
    }
}

#[test_only]
public fun test_return_transcript(t: Transcript, recipient: address) {
    transfer::public_transfer(t, recipient);
}

#[test_only]
public fun test_return_gradebook(gb: Gradebook, recipient: address) {
    transfer::public_transfer(gb, recipient);
}

#[test_only]
public fun test_return_admin_cap(cap: AdminCap, recipient: address) {
    transfer::public_transfer(cap, recipient);
}

#[test_only]
public fun test_return_school(school: School, recipient: address) {
    transfer::public_transfer(school, recipient);
}

#[test_only]
public fun get_latest_grade_value(
    gb: &Gradebook,
    student: address,
    course_id: u64
): Option<u8> {
    get_latest_grade(gb, student, course_id)
}
