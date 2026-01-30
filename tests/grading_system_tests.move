module grading_system::grading_system_tests;

use grading_system::grading_system::{
    // helpers
    create_school_for_test,
    register_student_and_return,
    test_return_transcript,
    test_return_gradebook,
    test_return_admin_cap,
    test_return_school,

    // getters / checks
    is_student_registered,
    get_transcript_student,
    create_course,
    course_exists,
    approve_instructor,
    assign_instructor_to_course,
    enroll_in_course,
    submit_grade,
    get_latest_grade_value,
    get_grade_history_len,
    correct_grade,

    Transcript
};

use sui::test_scenario::{Self as test_scenario, Scenario};

// ================================================================
// ============================= TEST 1 ===========================
// ================================================================
/// Student registers successfully and gets a Transcript
#[test]
fun test_register_student_success() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    // Create a fresh School + Gradebook + AdminCap
    let (mut school, gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    // Switch sender to the student
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    // Register and receive Transcript directly
    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    assert!(is_student_registered(&school, student), 0);
    assert!(get_transcript_student(&transcript) == student, 1);

    // Cleanup
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= TEST 2 ===========================
// ================================================================
/// Admin creates a course successfully
#[test]
fun test_create_course_success() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    assert!(course_exists(&school, course_id), 0);

    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= TEST 3 ===========================
// ================================================================
/// Non-admin cannot create a course
#[test]
#[expected_failure(abort_code = 300, location = grading_system::grading_system)]
fun test_create_course_not_admin_fails() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    let not_admin = @0xBEEF;
    test_scenario::next_tx(&mut sc, not_admin);

    let _id = create_course(
        &admin_cap,
        &mut school,
        b"Hacking 101".to_string(),
        5,
        test_scenario::ctx(&mut sc)
    );

    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= TEST 4 ============================
// ================================================================
/// Approved + assigned instructor can submit a grade successfully
/// AND student must be enrolled
#[test]
fun test_submit_grade_success() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, mut gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    // Admin creates course
    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    // Admin approves instructor
    let instructor = @0xC0FFEE;
    approve_instructor(
        &admin_cap,
        &mut school,
        instructor,
        test_scenario::ctx(&mut sc)
    );

    // Admin assigns instructor to the course (NEW)
    assign_instructor_to_course(
        &admin_cap,
        &mut school,
        course_id,
        instructor,
        test_scenario::ctx(&mut sc)
    );

    // Student registers + enrolls (NEW)
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    enroll_in_course(&mut school, course_id, test_scenario::ctx(&mut sc));

    test_scenario::next_tx(&mut sc, instructor);

    submit_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        95,
        b"Midterm".to_string(),
        test_scenario::ctx(&mut sc)
    );

    // Assertions: history length = 1 and latest grade = 95 (now from Gradebook)
    assert!(get_grade_history_len(&gradebook, student, course_id) == 1, 0);

    let latest = get_latest_grade_value(&gradebook, student, course_id);
    assert!(option::is_some(&latest), 1);
    assert!(option::borrow(&latest) == &95, 2);

    // Cleanup
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= TEST 5 ============================
// ================================================================
/// Unapproved instructor cannot submit a grade
#[test]
#[expected_failure(abort_code = 301, location = grading_system::grading_system)]
fun test_submit_grade_unapproved_instructor_fails() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, mut gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    // Student registers + enrolls (enrollment won't matter because instructor fails first)
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    enroll_in_course(&mut school, course_id, test_scenario::ctx(&mut sc));

    // Switch sender to a NOT approved instructor
    let bad_instructor = @0xBAD;
    test_scenario::next_tx(&mut sc, bad_instructor);

    submit_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        88,
        b"Should fail".to_string(),
        test_scenario::ctx(&mut sc)
    );

    // Cleanup won't run if abort happens
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= EXTRA TEST 6 =====================
// ================================================================
/// Approved instructor BUT not assigned to the course cannot submit a grade
#[test]
#[expected_failure(abort_code = 306, location = grading_system::grading_system)]
fun test_submit_grade_instructor_not_assigned_fails() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, mut gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    // Approve instructor but DO NOT assign to course
    let instructor = @0xC0FFEE;
    approve_instructor(
        &admin_cap,
        &mut school,
        instructor,
        test_scenario::ctx(&mut sc)
    );

    // Student registers + enrolls
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    enroll_in_course(&mut school, course_id, test_scenario::ctx(&mut sc));

    // Instructor tries to submit (should fail with 306)
    test_scenario::next_tx(&mut sc, instructor);

    submit_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        77,
        b"Should fail - not assigned".to_string(),
        test_scenario::ctx(&mut sc)
    );

    // Cleanup won't run if abort happens
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

// ================================================================
// ============================= EXTRA TEST 7 =====================
// ================================================================
/// Student not enrolled cannot be graded
#[test]
#[expected_failure(abort_code = 307, location = grading_system::grading_system)]
fun test_submit_grade_student_not_enrolled_fails() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, mut gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    // Admin creates course
    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    // Admin approves + assigns instructor
    let instructor = @0xC0FFEE;
    approve_instructor(&admin_cap, &mut school, instructor, test_scenario::ctx(&mut sc));
    assign_instructor_to_course(&admin_cap, &mut school, course_id, instructor, test_scenario::ctx(&mut sc));

    // Student registers BUT does NOT enroll
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    // Instructor submits grade -> should fail with EStudentNotEnrolled (307)
    test_scenario::next_tx(&mut sc, instructor);

    submit_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        90,
        b"Should fail - not enrolled".to_string(),
        test_scenario::ctx(&mut sc)
    );

   
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}


// ================================================================
// ============================= EXTRA TEST 8 =====================
// ================================================================
/// Instructor can correct a grade successfully (history becomes 2, latest changes)
#[test]
fun test_correct_grade_success() {
    let admin = @0xA11CE;
    let mut sc: Scenario = test_scenario::begin(admin);

    let (mut school, mut gradebook, admin_cap) =
        create_school_for_test(test_scenario::ctx(&mut sc));

    // Admin creates course
    let course_id = create_course(
        &admin_cap,
        &mut school,
        b"DSA".to_string(),
        6,
        test_scenario::ctx(&mut sc)
    );

    // Admin approves + assigns instructor
    let instructor = @0xC0FFEE;
    approve_instructor(&admin_cap, &mut school, instructor, test_scenario::ctx(&mut sc));
    assign_instructor_to_course(&admin_cap, &mut school, course_id, instructor, test_scenario::ctx(&mut sc));

    // Student registers + enrolls
    let student = @0xB0B;
    test_scenario::next_tx(&mut sc, student);

    let transcript: Transcript =
        register_student_and_return(&mut school, test_scenario::ctx(&mut sc));

    enroll_in_course(&mut school, course_id, test_scenario::ctx(&mut sc));

    // Instructor submits initial grade
    test_scenario::next_tx(&mut sc, instructor);

    submit_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        70,
        b"Initial".to_string(),
        test_scenario::ctx(&mut sc)
    );

    // Instructor corrects grade
    correct_grade(
        &school,
        &mut gradebook,
        student,
        course_id,
        85,
        b"Correction".to_string(),
        test_scenario::ctx(&mut sc)
    );

    // Assertions: history length = 2 and latest grade = 85
    assert!(get_grade_history_len(&gradebook, student, course_id) == 2, 0);

    let latest = get_latest_grade_value(&gradebook, student, course_id);
    assert!(option::is_some(&latest), 1);
    assert!(option::borrow(&latest) == &85, 2);

    // Cleanup
    test_return_transcript(transcript, student);
    test_return_gradebook(gradebook, admin);
    test_return_admin_cap(admin_cap, admin);
    test_return_school(school, admin);

    test_scenario::end(sc);
}

