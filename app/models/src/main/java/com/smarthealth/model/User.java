package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.index.Indexed;
import java.util.List;

@Document(collection = "users")
public class User {

    @Id
    private String userId;

    private String firstName;
    private String lastName;

    @Indexed(unique = true)
    private String email;

    private String password;
    private String address;
    private String phone;
    private String role; // "DOCTOR" or "PATIENT"

    // Constructors
    public User() {}

    public User(String firstName, String lastName, String email,
                String password, String address, String phone, String role) {
        this.firstName   = firstName;
        this.lastName    = lastName;
        this.email       = email;
        this.password    = password;
        this.address     = address;
        this.phone       = phone;
        this.role        = role;
    }

    // Getters and Setters
    public String getUserId()               { return userId; }
    public void setUserId(String userId)    { this.userId = userId; }

    public String getFirstName()                    { return firstName; }
    public void setFirstName(String firstName)      { this.firstName = firstName; }

    public String getLastName()                     { return lastName; }
    public void setLastName(String lastName)        { this.lastName = lastName; }

    public String getEmail()                        { return email; }
    public void setEmail(String email)              { this.email = email; }

    public String getPassword()                     { return password; }
    public void setPassword(String password)        { this.password = password; }

    public String getAddress()                      { return address; }
    public void setAddress(String address)          { this.address = address; }

    public String getPhone()                        { return phone; }
    public void setPhone(String phone)              { this.phone = phone; }

    public String getRole()                         { return role; }
    public void setRole(String role)                { this.role = role; }
}
