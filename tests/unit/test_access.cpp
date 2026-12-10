#include <QtTest>

#include "access.h"

#include <mantisbase/mantisbase.h>

using digisto::mb::authOrg;
using digisto::mb::authRole;
using digisto::mb::authUserId;
using digisto::mb::jsonNumber;
using digisto::mb::jsonString;
using digisto::mb::publicUser;
using digisto::mb::roleAllowed;

class TestAccess : public QObject
{
    Q_OBJECT

private slots:
    void jsonNumber_readsNumberAndString();
    void jsonNumber_missingUsesFallback();
    void jsonString_readsScalars();
    void authHelpers_readNestedUser();
    void roleAllowed_matchesListedRoles();
    void publicUser_stripsSecrets();
};

void TestAccess::jsonNumber_readsNumberAndString()
{
    const ::mb::json row{{"stock", 12.5}, {"qty", "3"}};
    QCOMPARE(jsonNumber(row, "stock", 0), 12.5);
    QCOMPARE(jsonNumber(row, "qty", 0), 3.0);
}

void TestAccess::jsonNumber_missingUsesFallback()
{
    const ::mb::json row{{"stock", nullptr}};
    QCOMPARE(jsonNumber(row, "missing", 9), 9.0);
    QCOMPARE(jsonNumber(row, "stock", 4), 4.0);
}

void TestAccess::jsonString_readsScalars()
{
    const ::mb::json row{{"name", "Tea"}, {"active", true}, {"count", 2}};
    QCOMPARE(QString::fromStdString(jsonString(row, "name")), QStringLiteral("Tea"));
    QCOMPARE(QString::fromStdString(jsonString(row, "active")), QStringLiteral("true"));
    QCOMPARE(QString::fromStdString(jsonString(row, "count")), QStringLiteral("2"));
    QCOMPARE(QString::fromStdString(jsonString(row, "missing", "x")), QStringLiteral("x"));
}

void TestAccess::authHelpers_readNestedUser()
{
    const ::mb::json nested{
        {"user",
         {{"id", "teller-1"},
          {"role", "cashier"},
          {"organization", "org-9"}}}
    };
    QCOMPARE(QString::fromStdString(authUserId(nested)), QStringLiteral("teller-1"));
    QCOMPARE(QString::fromStdString(authRole(nested)), QStringLiteral("cashier"));
    QCOMPARE(QString::fromStdString(authOrg(nested)), QStringLiteral("org-9"));

    const ::mb::json flat{{"id", "a"}, {"role", "admin"}, {"organization", "o"}};
    QCOMPARE(QString::fromStdString(authUserId(flat)), QStringLiteral("a"));
    QCOMPARE(QString::fromStdString(authRole(flat)), QStringLiteral("admin"));
    QCOMPARE(QString::fromStdString(authOrg(flat)), QStringLiteral("o"));
}

void TestAccess::roleAllowed_matchesListedRoles()
{
    const ::mb::json auth{{"role", "manager"}};
    QVERIFY(roleAllowed(auth, {"admin", "manager"}));
    QVERIFY(!roleAllowed(auth, {"cashier"}));
}

void TestAccess::publicUser_stripsSecrets()
{
    ::mb::json user{
        {"id", "1"},
        {"name", "Ada"},
        {"password", "secret"},
        {"pin", "hashed"},
        {"role", "admin"}
    };
    const auto pub = publicUser(user);
    QVERIFY(!pub.contains("password"));
    QVERIFY(!pub.contains("pin"));
    QCOMPARE(pub.value("has_pin", false), true);
    QCOMPARE(QString::fromStdString(pub.value("name", "")), QStringLiteral("Ada"));
}

QTEST_MAIN(TestAccess)
#include "test_access.moc"
